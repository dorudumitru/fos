#!/usr/bin/env bash
# depends: base

[[ -x "$HOME/.local/bin/lazydocker" ]] && exit 0
mkdir -p "$HOME/.local/bin"
curl -fsSL https://raw.githubusercontent.com/jesseduffield/lazydocker/master/scripts/install_update_linux.sh | bash
