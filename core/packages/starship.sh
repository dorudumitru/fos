#!/usr/bin/env bash
# depends: base

command -v starship >/dev/null && exit 0
curl -fsS https://starship.rs/install.sh | sh -s -- -y
