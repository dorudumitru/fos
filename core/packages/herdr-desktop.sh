#!/usr/bin/env bash
# depends: base

if command -v herdr-app >/dev/null || [[ -x "$HOME/.local/bin/herdr-app" ]]; then
  echo "[SKIP] herdr-app is already installed"
  exit 0
fi

curl -fsSL https://releases.herdr.dev/app/install.sh | sh
