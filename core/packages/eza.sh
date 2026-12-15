#!/usr/bin/env bash
# depends: rust

source "${CARGO_HOME:-$HOME/.cargo}/env"
if ! command -v eza >/dev/null; then
  cargo install eza
fi
