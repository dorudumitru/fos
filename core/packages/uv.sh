#!/usr/bin/env bash
# depends: base

if command -v uv >/dev/null || [[ -x "$HOME/.local/bin/uv" ]]; then
  echo "[SKIP] uv is already installed"
  exit 0
fi

curl -LsSf https://astral.sh/uv/install.sh | sh
