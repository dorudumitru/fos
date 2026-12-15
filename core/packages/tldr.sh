#!/usr/bin/env bash
# depends: rust

source "${CARGO_HOME:-$HOME/.cargo}/env"
if command -v tldr >/dev/null && [[ $(tldr --version 2>/dev/null) == tealdeer* ]]; then
  echo "[SKIP] Tealdeer is already installed"
  exit 0
fi
cargo install tealdeer
