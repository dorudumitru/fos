#!/usr/bin/env bash
set -euo pipefail

# Case-sensitive comment labels. Each label becomes a lowercase .pub filename.
required_keys=("Personal")
optional_keys=("Work")
ssh_dir="$HOME/.ssh"
remote_name="origin"
remote_url="git@github.com:dorudumitru/fos.git"

fail() { echo "[ERR] $*" >&2; exit 1; }

root=$(dirname "$(realpath "${BASH_SOURCE[0]}")")
labels=("${required_keys[@]}" "${optional_keys[@]}")
(( ${#labels[@]} )) || fail "Configure at least one key."
declare -A filenames=()
for label in "${labels[@]}"; do
  [[ $label =~ ^[[:alnum:]_][[:alnum:]_.\ -]*$ ]] || fail "Invalid key label: '$label'"
  file=${label,,}.pub
  [[ -z ${filenames[$file]:-} ]] || fail "Duplicate key filename: $file"
  filenames[$file]=1
done

mkdir -p "$ssh_dir"
chmod 700 "$ssh_dir"

# rm "$HOME"/.ssh/work.pub
# ssh-add -L | grep "Work" >"$HOME"/.ssh/work.pub
# chmod 644 "$HOME"/.ssh/work.pub

if ! keys=$(ssh-add -L); then
  fail "Could not list SSH keys. Check that the agent is running and has identities loaded."
fi

# Match only the comment after the key type and encoded key.
declare -A selected=()
while IFS= read -r key; do
  read -r type data comment <<< "$key"
  matched=''
  for label in "${labels[@]}"; do
    [[ $comment == *"$label"* ]] || continue
    [[ -z $matched ]] || fail "One key matches both '$matched' and '$label'."
    [[ -z ${selected[$label]:-} ]] || fail "Multiple SSH public keys matching '$label' found."
    matched=$label
    selected[$label]=$key
  done
done <<< "$keys"

for label in "${required_keys[@]}"; do
  [[ -n ${selected[$label]:-} ]] || fail "No SSH public key matching '$label' found."
done

# Stage every export before replacing any existing files.
tmp_dir=$(mktemp -d "$ssh_dir/.export.XXXXXXXX")
trap 'rm -rf -- "$tmp_dir"' EXIT
for label in "${labels[@]}"; do
  [[ -n ${selected[$label]:-} ]] || continue
  file=${label,,}.pub
  [[ ! -d $ssh_dir/$file ]] || fail "$ssh_dir/$file is a directory."
  printf '%s\n' "${selected[$label]}" > "$tmp_dir/$file"
  chmod 644 "$tmp_dir/$file"
done

for label in "${labels[@]}"; do
  file=${label,,}.pub
  if [[ -f $tmp_dir/$file ]]; then
    mv -T -- "$tmp_dir/$file" "$ssh_dir/$file"
    echo "[OK] $label SSH public key exported."
  else
    echo "[SKIP] No $label key loaded."
  fi
done

git -C "$root" remote set-url "$remote_name" "$remote_url" ||
  fail "Could not configure Git remote $remote_name in $root."
echo "[OK] Git remote $remote_name configured."
