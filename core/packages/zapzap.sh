#!/usr/bin/env bash
# depends: flatpak

app=com.rtosta.zapzap
if flatpak info "$app" >/dev/null 2>&1; then
  echo "[SKIP] $app is already installed"
  exit 0
fi
flatpak install -y flathub "$app"
