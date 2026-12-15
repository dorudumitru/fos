#!/usr/bin/env bash
# depends: base

sudo dnf -y install zsh util-linux-user
if [[ ! -d "$HOME/.oh-my-zsh" ]]; then
  curl -fsSL https://raw.githubusercontent.com/ohmyzsh/ohmyzsh/master/tools/install.sh |
    RUNZSH=no CHSH=no KEEP_ZSHRC=yes sh
fi

plugins="$HOME/.oh-my-zsh/custom/plugins"
for repo in zsh-users/zsh-autosuggestions zdharma-continuum/fast-syntax-highlighting; do
  dest="$plugins/${repo##*/}"
  if [[ ! -d $dest ]]; then
    git clone "https://github.com/$repo.git" "$dest"
  fi
done

shell=$(getent passwd "$USER" | cut -d: -f7)
if [[ ${shell##*/} != zsh ]]; then
  sudo chsh -s /bin/zsh "$USER"
fi
