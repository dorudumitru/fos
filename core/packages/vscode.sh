#!/usr/bin/env bash

repo=/etc/yum.repos.d/vscode.repo
if [[ ! -e $repo && ! -L $repo ]]; then
  sudo rpm --import https://packages.microsoft.com/keys/microsoft.asc
  sudo tee "$repo" >/dev/null <<'REPO'
[code]
name=Visual Studio Code
baseurl=https://packages.microsoft.com/yumrepos/vscode
enabled=1
autorefresh=1
type=rpm-md
gpgcheck=1
gpgkey=https://packages.microsoft.com/keys/microsoft.asc
REPO
fi

sudo dnf install code -y
