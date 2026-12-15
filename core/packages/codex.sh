#!/usr/bin/env bash
# depends: nvm

export NVM_DIR="${NVM_DIR:-$HOME/.nvm}"
source "$NVM_DIR/nvm.sh"
nvm use --silent default
[[ -x "$NVM_BIN/codex" ]] || npm install -g @openai/codex
