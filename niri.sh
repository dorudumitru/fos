#!/usr/bin/env bash
set -euo pipefail

root=$(dirname "$(realpath "${BASH_SOURCE[0]}")")
cd "$root"
target="$HOME/.config/niri"
bin="$HOME/.local/bin"
dry=false
case "${1:-}" in
  --dry|--dry-run) dry=true ;;
  -h|--help) echo "Usage: ./niri.sh [--dry]"; exit 0 ;;
  '') ;;
  *) echo "Usage: ./niri.sh [--dry]" >&2; exit 2 ;;
esac

fail() { echo "[ERR] $*" >&2; exit 1; }

command -v niri >/dev/null || fail "Install Niri before running this script."
for dir in "$HOME/.config" "$target"; do
  [[ ! -L $dir ]] || fail "Refusing to deploy through symlink: $dir"
done
[[ -f "$target/dms/windowrules.kdl" ]] || fail "Missing $target/dms/windowrules.kdl. Set up DMS first."

tmp=$(mktemp -d)
trap 'rm -rf -- "$tmp"' EXIT
# Validate relative includes against the live DMS files without managing them.
ln -s "$target/dms" "$tmp/dms"
files=(niri/.config/niri/*.kdl)
for src in "${files[@]}"; do
  ln -s "$root/$src" "$tmp/${src##*/}"
  dest=$target/${src##*/}
  [[ ! -d $dest ]] || fail "Expected a file at $dest, found a directory."
done
niri validate -c "$tmp/config.kdl"

install_oniri() {
  if command -v oniri >/dev/null || [[ -x "$bin/oniri" ]]; then
    echo "[SKIP] Oniri is already installed"
    return
  fi
  [[ ! -e $bin/oniri && ! -L $bin/oniri ]] || fail "Cannot replace $bin/oniri"
  [[ $(uname -m) == x86_64 ]] || fail "The official Oniri binary requires x86_64. Build Oniri from source first."
  echo "[INSTALL] Oniri -> $bin/oniri"
  if $dry; then return; fi

  curl -fsSL https://api.github.com/repos/Antiz96/oniri/releases/latest -o "$tmp/release.json"
  python3 - "$tmp/release.json" > "$tmp/asset" <<'PY'
import json, sys
with open(sys.argv[1]) as f:
    assets = json.load(f)["assets"]
binary, = [a for a in assets if a["name"].startswith("oniri-") and a["name"].endswith("-x86_64")]
print(binary["browser_download_url"])
PY
  local url checksum
  url=$(<"$tmp/asset")
  curl -fsSL "$url" -o "$tmp/oniri"
  curl -fsSL "$url.sha256" -o "$tmp/oniri.sha256"
  checksum=$(awk 'NR == 1 {print $1}' "$tmp/oniri.sha256")
  [[ $checksum =~ ^[[:xdigit:]]{64}$ ]] || fail "Invalid Oniri checksum"
  (cd "$tmp" && printf '%s  oniri\n' "$checksum" | sha256sum -c -)
  install -Dm755 "$tmp/oniri" "$bin/oniri"
}

if ! command -v stow >/dev/null; then
  if $dry; then
    echo "[INSTALL] GNU Stow"
  else
    ./install.sh core/packages/stow
    command -v stow >/dev/null || fail "GNU Stow is unavailable"
  fi
fi
install_oniri

for src in "${files[@]}"; do
  dest=$target/${src##*/}
  if [[ -L $dest && $dest -ef $src ]]; then
    echo "[SKIP] $dest"
    continue
  fi
  if [[ -e $dest || -L $dest ]]; then
    backup="$dest.backup.XXXXXXXX"
    if ! $dry; then
      backup=$(mktemp "$backup")
      mv -T -- "$dest" "$backup"
    fi
    echo "[BACKUP] $dest -> $backup"
  fi
  echo "[LINK] $dest -> $root/$src"
done
if ! $dry; then
  stow --no-folding --dir="$root" --target="$HOME" -S niri
  echo "[OK] Niri configured. Oniri starts with your next Niri session."
fi
