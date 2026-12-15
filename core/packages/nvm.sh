#!/usr/bin/env bash
# depends: base

export NVM_DIR="${NVM_DIR:-$HOME/.nvm}"
if [[ ! -s "$NVM_DIR/nvm.sh" ]]; then
  mkdir -p "$NVM_DIR"
  curl -fsSL https://raw.githubusercontent.com/nvm-sh/nvm/v0.42.0/install.sh | PROFILE=/dev/null bash
fi
source "$NVM_DIR/nvm.sh"
if ! nvm use --silent default; then
  nvm install --lts
  nvm alias default "$(nvm current)"
fi
