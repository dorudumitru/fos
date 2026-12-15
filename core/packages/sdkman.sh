#!/usr/bin/env bash
# depends: base

[[ -s "$HOME/.sdkman/bin/sdkman-init.sh" ]] && exit 0
curl -fsSL "https://get.sdkman.io" | bash
