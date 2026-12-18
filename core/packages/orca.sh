#!/usr/bin/env bash
# depends: base
set -euo pipefail

# Orca self-updates in-app through dnf once installed; this only bootstraps it.
if rpm -q orca-ide >/dev/null 2>&1; then
  echo "[SKIP] orca-ide is already installed"
  exit 0
fi

case $(uname -m) in
  x86_64) arch=x86_64 ;;
  aarch64|arm64) arch=aarch64 ;;
  *) echo "Unsupported Orca architecture: $(uname -m)" >&2; exit 1 ;;
esac

tmp=$(mktemp -d)
trap 'rm -rf -- "$tmp"' EXIT

# Orca ships no dnf repo; resolve the latest RPM and its sha256 from GitHub.
curl -fsSL https://api.github.com/repos/stablyai/orca/releases/latest -o "$tmp/release.json"
python3 - "$tmp/release.json" "$arch" > "$tmp/asset" <<'PY'
import json, sys
with open(sys.argv[1]) as f:
    assets = json.load(f)["assets"]
binary, = [a for a in assets
           if a["name"].startswith("orca-ide-") and a["name"].endswith(f".{sys.argv[2]}.rpm")]
digest = binary.get("digest", "")
if not digest.startswith("sha256:"):
    sys.exit(f"No sha256 digest published for {binary['name']}")
print(binary["browser_download_url"])
print(digest[len("sha256:"):])
PY
mapfile -t asset < "$tmp/asset"

curl -fL "${asset[0]}" -o "$tmp/orca.rpm"
(cd "$tmp" && printf '%s  orca.rpm\n' "${asset[1]}" | sha256sum -c -)

sudo dnf install -y --nogpgcheck "$tmp/orca.rpm"

shopt -s nullglob
appimages=("$HOME/Applications"/orca-linux*.AppImage)
shopt -u nullglob
if (( ${#appimages[@]} )); then
  echo "[NOTE] Orca AppImage still present: ${appimages[0]}"
  echo "Remove it and its desktop entry to keep only the RPM install."
fi
echo "Run Orca once to finish setup and register the orca CLI."
