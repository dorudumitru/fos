#!/usr/bin/env bash

if [[ ! -f /etc/yum.repos.d/gh-cli.repo ]]; then
  sudo dnf install dnf5-plugins -y
  sudo dnf config-manager addrepo --from-repofile=https://cli.github.com/packages/rpm/gh-cli.repo -y
fi

sudo dnf install gh -y
