#!/usr/bin/env bash
set -euo pipefail

sudo -v && curl -fsSL https://install.duxlabs.dev | sh -s -- -c niri -t ghostty --all-features -y
