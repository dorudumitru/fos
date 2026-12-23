#!/usr/bin/env bash
# depends: core/packages/base

command -v zapfast >/dev/null && exit 0
curl -fsSL https://zapfast.rocks/install | sh
