#!/usr/bin/env bash
# depends: base

sudo dnf install rsms-inter-fonts jetbrains-mono-fonts -y

dir="$HOME/.local/share/fonts/SymbolsNerdFont"
url=https://github.com/ryanoasis/nerd-fonts/releases/latest/download/NerdFontsSymbolsOnly.zip
fonts=(SymbolsNerdFont-Regular.ttf SymbolsNerdFontMono-Regular.ttf)

valid_fonts() {
  local font
  for font in "${fonts[@]}"; do
    fc-scan "$1/$font" >/dev/null 2>&1 || return 1
  done
}

if valid_fonts "$dir"; then
  echo "[SKIP] Nerd Fonts Symbols are already installed"
  exit 0
fi

tmp=$(mktemp -d)
trap 'rm -rf -- "$tmp"' EXIT
curl -fsSL "$url" -o "$tmp/nerd.zip"
unzip -j "$tmp/nerd.zip" '*.ttf' -d "$tmp/fonts"
if ! valid_fonts "$tmp/fonts"; then
  echo "Missing or invalid Nerd Fonts Symbols files" >&2
  exit 1
fi

mkdir -p "$dir"
for font in "${fonts[@]}"; do
  install -m 644 "$tmp/fonts/$font" "$dir/$font"
done
fc-cache -f "$dir"
