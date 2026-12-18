#!/usr/bin/env bash
# depends: base
set -eo pipefail

sudo dnf install rsms-inter-fonts jetbrains-mono-fonts fira-code-fonts -y

tmp=$(mktemp -d)
trap 'rm -rf -- "$tmp"' EXIT

download_symbols() {
  local url=https://github.com/ryanoasis/nerd-fonts/releases/latest/download/NerdFontsSymbolsOnly.zip
  curl -fsSL "$url" -o "$tmp/nerd.zip"
  unzip -j "$tmp/nerd.zip" '*.ttf' -d "$1"
}

download_lilex() {
  local url=https://github.com/mishamyrt/Lilex/releases/latest/download/Lilex.zip
  curl -fsSL "$url" -o "$tmp/lilex.zip"
  unzip -j "$tmp/lilex.zip" "variable/*.ttf" "ttf/*.ttf" -d "$1"
  mv "$1/Lilex[wght].ttf" "$1/Lilex-Variable.ttf"
  mv "$1/Lilex-Italic[wght].ttf" "$1/Lilex-Italic-Variable.ttf"
}

valid_fonts() {
  local dir=$1 font
  shift
  for font in "$@"; do
    fc-scan "$dir/$font" >/dev/null 2>&1 || return 1
  done
}

install_fonts() {
  local family=$1 download=$2 font
  local dir="$HOME/.local/share/fonts/$family" staging="$tmp/$family"
  shift 2

  if valid_fonts "$dir" "$@"; then
    echo "[SKIP] $family fonts are already installed"
    return 0
  fi

  mkdir -p "$staging"
  "$download" "$staging"
  if ! valid_fonts "$staging" "$@"; then
    echo "Missing or invalid $family files" >&2
    exit 1
  fi

  mkdir -p "$dir"
  for font in "$@"; do
    install -m 644 "$staging/$font" "$dir/$font"
  done
  fc-cache -f "$dir"
}

install_fonts SymbolsNerdFont download_symbols SymbolsNerdFont-Regular.ttf SymbolsNerdFontMono-Regular.ttf
install_fonts Lilex download_lilex \
  Lilex-{Variable,Italic-Variable}.ttf \
  Lilex-{Regular,Italic}.ttf \
  Lilex-{Thin,ExtraLight,Medium,Bold}{,Italic}.ttf
