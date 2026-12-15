#!/usr/bin/env bash
# depends: base

if [[ ! -x "$HOME/.opencode/bin/opencode" ]]; then
  curl -fsSL https://opencode.ai/install | bash -s -- --no-modify-path
fi
