#!/usr/bin/env bash
# depends: base
set -euo pipefail

app="$HOME/.local/opt/jetbrains-toolbox"
launcher="$HOME/.local/bin/jetbrains-toolbox"
if [[ -x "$HOME/.local/share/JetBrains/Toolbox/bin/jetbrains-toolbox" ]]; then
  app="$HOME/.local/share/JetBrains/Toolbox"
fi

if [[ ! -x "$app/bin/jetbrains-toolbox" ]]; then
  case $(uname -m) in
    x86_64) platform=linux ;;
    aarch64|arm64) platform=linuxARM64 ;;
    *) echo "Unsupported Toolbox architecture: $(uname -m)" >&2; exit 1 ;;
  esac

  mkdir -p "$HOME/.local/opt"
  tmp=$(mktemp -d "$HOME/.local/opt/.toolbox.XXXXXXXX")
  trap 'rm -rf -- "$tmp"' EXIT
  cd "$tmp"

  curl -fsSL 'https://data.services.jetbrains.com/products/releases?code=TBA&latest=true&type=release' -o releases.json
  python3 - "$platform" > urls <<'PY'
import json, sys
with open("releases.json") as f:
    download = json.load(f)["TBA"][0]["downloads"][sys.argv[1]]
print(download["link"])
print(download["checksumLink"])
PY
  mapfile -t urls < urls
  curl -fL "${urls[0]}" -o toolbox.tar.gz
  curl -fsSL "${urls[1]}" -o checksum
  awk 'NR == 1 {print $1 "  toolbox.tar.gz"}' checksum | sha256sum -c -

  mkdir extracted
  tar -xzf toolbox.tar.gz --strip-components=1 -C extracted
  [[ -x extracted/bin/jetbrains-toolbox ]] || { echo "Unexpected Toolbox archive layout" >&2; exit 1; }
  mv -T extracted "$app"
fi

mkdir -p "$HOME/.local/bin"
if [[ $launcher -ef $app/bin/jetbrains-toolbox ]]; then
  echo "[SKIP] JetBrains Toolbox is already installed"
  exit 0
fi
if [[ -L $launcher && ! -e $launcher ]]; then
  unlink "$launcher"
fi
ln -sT "$app/bin/jetbrains-toolbox" "$launcher"
echo "Run $launcher to finish desktop setup."
