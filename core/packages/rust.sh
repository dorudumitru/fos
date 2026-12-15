#!/usr/bin/env bash
# depends: base

if [[ ! -x "${CARGO_HOME:-$HOME/.cargo}/bin/cargo" ]]; then
  curl --proto '=https' --tlsv1.2 -sSf https://sh.rustup.rs | sh -s -- -y
fi
