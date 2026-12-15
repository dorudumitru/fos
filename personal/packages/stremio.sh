#!/usr/bin/env bash
# depends: core/packages/flatpak

app=com.stremio.Stremio
if flatpak info "$app" >/dev/null 2>&1; then
  echo "[SKIP] $app is already installed"
  exit 0
fi
flatpak install -y flathub "$app"
