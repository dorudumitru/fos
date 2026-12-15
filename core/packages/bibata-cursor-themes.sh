#!/usr/bin/env bash

project=peterwu/rendezvous
repos=$(dnf -q repo list --enabled)
if ! awk -v id="copr:copr.fedorainfracloud.org:${project//\//:}" '$1 == id { found=1 } END { exit !found }' <<< "$repos"; then
  sudo dnf copr enable "$project" -y
fi
sudo dnf install bibata-cursor-themes -y
