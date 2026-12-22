#!/usr/bin/env bash

arch=$(uname -m)
case "$arch" in
  x86_64|aarch64) ;;
  *) echo "Unsupported OpenCode Desktop architecture: $arch" >&2; exit 1 ;;
esac

url=https://github.com/anomalyco/opencode/releases/latest/download
sudo dnf install -y "$url/opencode-desktop-linux-$arch.rpm"
