#!/usr/bin/env bash

legacy=()
for pkg in docker docker-client docker-client-latest docker-common docker-latest \
  docker-latest-logrotate docker-logrotate docker-engine; do
  if rpm -q "$pkg" >/dev/null; then legacy+=("$pkg"); fi
done
if (( ${#legacy[@]} )); then
  sudo dnf remove -y "${legacy[@]}"
fi

sudo dnf -y install dnf-plugins-core
[[ -f /etc/yum.repos.d/docker-ce.repo ]] || sudo dnf config-manager addrepo --from-repofile https://download.docker.com/linux/fedora/docker-ce.repo
sudo dnf install -y docker-ce docker-ce-cli containerd.io docker-buildx-plugin docker-compose-plugin
sudo systemctl enable --now docker
sudo groupadd -f docker
sudo usermod -aG docker "$USER"
echo "Log out and back in for Docker group changes to take effect."
