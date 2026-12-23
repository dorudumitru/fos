#!/usr/bin/env bash
# depends: base wl-clipboard wtype

command -v hex >/dev/null && exit 0
curl -fsSL https://anoma.ly/hex/install-linux.sh | sh
