#!/usr/bin/env bash

if [[ ! -f /etc/yum.repos.d/brave-browser.repo ]]; then
  sudo dnf install dnf5-plugins -y
  sudo dnf config-manager addrepo --from-repofile=https://brave-browser-rpm-release.s3.brave.com/brave-browser.repo -y
fi

sudo dnf install brave-browser -y

# Managed policies apply to every Brave profile on this machine.
policy="$(dirname "$(realpath "${BASH_SOURCE[0]}")")/../configs/brave/policies.json"
target=/etc/brave/policies/managed/fos.json
if ! cmp -s "$policy" "$target"; then
  sudo install -D -m 0644 "$policy" "$target"
fi
