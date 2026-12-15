#!/usr/bin/env bash
set -euo pipefail
shopt -s nullglob

root=$(dirname "$(realpath "${BASH_SOURCE[0]}")")
cd "$root"
dry=false
targets=()
mode=preflight

fail() { echo "$*" >&2; exit 1; }

for arg in "$@"; do
  case $arg in
    --dry|--dry-run) dry=true ;;
    -h|--help)
      cat <<'HELP'
Usage: ./install.sh [--dry] [profile[/packages|scripts|dotfiles[/name]] ...]
Defaults to core. A profile runs packages, scripts, then dotfiles.
Examples:
  ./install.sh personal/packages
  ./install.sh personal/packages/neovim work/scripts
  ./install.sh core/dotfiles/zsh
In scripts/, .sh files run during setup. Other executables are linked
into ~/.local/bin under their filename, dropping a final .py suffix.
Example: ./install.sh core/scripts/find-project
Package scripts can declare prerequisites with # depends: rust nvm
Names resolve in the same profile. Use core/packages/rust across profiles.
Each dotfiles subdirectory mirrors HOME, e.g. zsh/.zshrc.
HELP
      exit ;;
    *) targets+=("${arg%/}") ;;
  esac
done
(( ${#targets[@]} )) || targets=(core)

declare -A state=()

SECONDS=0
active_target=''
stage=''
packages_done=0 scripts_done=0 commands_linked=0 commands_existing=0
dotfiles_done=0 backups=0 links_created=0 links_existing=0
preview_complete=true

summary_row() { printf '%-30s %8s\n' "$1" "$2"; }

finish() {
  local status=$1 elapsed=$SECONDS action=completed
  set +e
  if [[ -n $stage ]]; then rm -rf -- "$stage"; fi
  if (( status != 0 )); then
    exec 1>&2
    if [[ $mode == preflight ]]; then
      echo "[ERR] Validation failed. No installation changes were made."
    fi
  fi
  if $dry; then
    printf '\nInstallation preview\n'
    action=planned
  else
    printf '\nInstallation summary\n'
  fi
  echo '---------------------------------------'
  summary_row "Packages $action" "$packages_done"
  summary_row "Scripts $action" "$scripts_done"
  if $dry; then
    summary_row "Commands to link" "$commands_linked"
  else
    summary_row "Commands linked" "$commands_linked"
  fi
  summary_row "Existing command links" "$commands_existing"
  summary_row "Dotfile packages $action" "$dotfiles_done"
  if ! $preview_complete; then
    echo "Dotfile links and backups unknown without Stow."
  else
    if $dry; then
      summary_row "Dotfiles to link" "$links_created"
      summary_row "Backups needed" "$backups"
    else
      summary_row "Dotfiles linked" "$links_created"
      summary_row "Backups created" "$backups"
    fi
    summary_row "Existing dotfile links" "$links_existing"
  fi
  summary_row "Failed" "$((status != 0))"
  printf '%-30s  %02dm %02ds\n' Duration "$((elapsed / 60))" "$((elapsed % 60))"
  if (( status != 0 )); then
    printf '\nFailed target: %s\nRetry: ./install.sh' "$active_target"
    if $dry; then printf ' --dry'; fi
    printf ' %q\n' "$active_target"
  fi
  exit "$status"
}
trap 'finish "$?"' EXIT

run_script() {
  local script=$1 reason=${2:-} line dep path
  local -a deps
  local fos_existing=false status
  active_target=${script%.sh}
  case ${state[$script]:-} in
    done) return 0 ;;
    running) fail "Circular dependency at $script" ;;
  esac
  [[ -f $script ]] || fail "Missing script: $script $reason"
  state[$script]=running

  if [[ $script == */packages/* ]]; then
    while IFS= read -r -u 3 line || [[ -n $line ]]; do
      [[ $line == '# depends:'* ]] || continue
      read -ra deps <<< "${line#*:}"
      for dep in "${deps[@]}"; do
        [[ $dep =~ ^((core|personal|work)/packages/)?[[:alnum:]_][[:alnum:]_.+-]*$ ]] ||
          fail "Invalid dependency '$dep' in $script"
        path=${dep%.sh}.sh
        if [[ $path != */* ]]; then path=${script%/*}/$path; fi
        run_script "$path" "(required by $script)"
      done
    done 3< "$script"
  fi

  active_target=${script%.sh}
  if [[ $mode == preflight ]]; then
    bash -n "$script"
    # fos.sh installs its own command during the scripts phase.
    if [[ $script == core/scripts/fos.sh ]]; then
      check_command "$script" fos
    fi
    state[$script]=done
    return 0
  fi

  if [[ $script == core/scripts/fos.sh && -L $HOME/.local/bin/fos && $HOME/.local/bin/fos -ef $script ]]; then
    fos_existing=true
  fi
  if $dry; then
    echo "[DRY] $script${reason:+ $reason}"
  else
    echo "[RUN] $script"
    bash -eo pipefail "$script" || {
      status=$?
      echo "[ERR] $script" >&2
      exit "$status"
    }
    echo "[OK] $script"
  fi
  if [[ $script == */packages/* ]]; then
    ((++packages_done))
  else
    ((++scripts_done))
    if [[ $script == core/scripts/fos.sh ]]; then
      if $fos_existing; then ((++commands_existing)); else ((++commands_linked)); fi
    fi
  fi
  state[$script]=done
}

# Check directory entries only. File symlinks still follow normal backup rules.
check_dotfile_dirs() (
  local tree=${1%/} entry target
  shopt -s globstar dotglob
  for entry in "$tree"/**/*; do
    [[ ! -L $entry && -d $entry ]] || continue
    target=$HOME/${entry#"$tree"/}
    if [[ -L $target ]]; then
      fail "[ERR] Cannot deploy dotfiles through a symlinked directory: $target -> $(readlink -- "$target")"
    fi
  done
)

stow_packages() {
  local dir=$1 package
  local selection=$active_target
  shift
  (( $# )) || return 0
  if ! command -v stow >/dev/null; then
    run_script core/packages/stow.sh
    if [[ $mode == deploy ]] && ! $dry && ! command -v stow >/dev/null; then
      fail "GNU Stow is still unavailable. Cannot deploy dotfiles."
    fi
  fi

  active_target=$selection
  local -a packages=()
  for package in "$@"; do
    if [[ $mode == deploy ]]; then echo "Stow ${package%/} into $HOME"; fi
    package=${package%/}
    packages+=("${package##*/}")
  done
  if ! command -v stow >/dev/null; then
    # Without Stow, conservatively check source directories including ignored ones.
    for package in "$@"; do check_dotfile_dirs "$package"; done
    if [[ $mode == deploy ]]; then
      preview_complete=false
      ((dotfiles_done += $#))
    fi
    return 0
  fi

  # Let Stow resolve ignore rules and detect package collisions before touching HOME.
  stage=$(mktemp -d)
  local -a cmd=(stow --no-folding --dir="$root/$dir")
  "${cmd[@]}" --target="$stage" -S "${packages[@]}"
  check_dotfile_dirs "$stage"
  if [[ $mode == deploy ]]; then
    deploy_dotfiles "${cmd[@]}" --target="$HOME" -S "${packages[@]}"
    ((dotfiles_done += $#))
  fi
  rm -rf -- "$stage"
  stage=''
}

deploy_dotfiles() {
  local link relative target backup status
  local -a pending=()
  shopt -s globstar dotglob
  for link in "$stage"/**/*; do
    relative=${link#"$stage"/}
    target=$HOME/$relative
    if [[ -L $link ]]; then
      if [[ -L $target && $target -ef $link ]]; then
        ((++links_existing))
        if $dry; then echo "[SKIP] $target"; fi
        continue
      fi
      pending+=("$relative")
    elif [[ -d $target && ! -L $target ]]; then
      continue
    fi
    if [[ -e $target || -L $target ]]; then
      if $dry; then
        echo "[BACKUP] $target -> $target.backup.XXXXXXXX"
      elif [[ -d $target && ! -L $target ]]; then
        backup=$(mktemp -d -- "$target.backup.XXXXXXXX")
      else
        backup=$(mktemp -- "$target.backup.XXXXXXXX")
      fi
      if ! $dry; then
        echo "[BACKUP] $target -> $backup"
        mv -T -- "$target" "$backup"
      fi
      ((++backups))
    fi
    if $dry; then
      if [[ -L $link ]]; then
        echo "[LINK] $target -> $(realpath -m "$link")"
      else
        echo "[CREATE] $target"
      fi
    fi
  done
  shopt -u globstar dotglob
  if ! $dry; then
    "$@" || {
      status=$?
      # Stow may have created only some links before failing.
      for relative in "${pending[@]}"; do
        if [[ -L $HOME/$relative && $HOME/$relative -ef $stage/$relative ]]; then
          ((++links_created))
        fi
      done
      return "$status"
    }
  fi
  links_created=$((links_created + ${#pending[@]}))
}

declare -A command_sources=()

check_command() {
  local source=$root/$1 dest=$HOME/.local/bin/$2 parent
  [[ -f $source && -x $source ]] || fail "Not executable: $1"
  for parent in "$HOME/.local" "$HOME/.local/bin"; do
    if [[ ( -e $parent || -L $parent ) && ! -d $parent ]]; then
      fail "Cannot install $1: $parent is not a directory"
    fi
  done
  if [[ -n ${command_sources[$dest]:-} && ${command_sources[$dest]} != "$source" ]]; then
    fail "Conflicting commands for $dest: ${command_sources[$dest]} and $source"
  fi
  command_sources[$dest]=$source
  if [[ -L $dest && $dest -ef $source ]]; then return 0; fi
  if [[ -e $dest || -L $dest ]]; then
    fail "Cannot install $1: $dest already exists"
  fi
}

install_command() {
  local source=$root/$1 name=${1##*/} dest
  dest=$HOME/.local/bin/${name%.py}
  active_target=$1
  check_command "$1" "${name%.py}"
  if [[ $mode == preflight ]]; then return 0; fi
  if [[ -L $dest && $dest -ef $source ]]; then
    ((++commands_existing))
    echo "[SKIP] $dest"
    return 0
  fi
  echo "[LINK] $dest -> $source"
  if ! $dry; then
    mkdir -p "$HOME/.local/bin"
    ln -sT "$source" "$dest"
  fi
  ((++commands_linked))
}

run_target() {
  local path=$1 profile group name script
  active_target=$path
  [[ $path =~ ^(core|personal|work)(/(packages|scripts|dotfiles)(/([[:alnum:]_][[:alnum:]_.+-]*))?)?$ ]] ||
    fail "Invalid target: $path (see --help)"
  profile=${BASH_REMATCH[1]}
  group=${BASH_REMATCH[3]}
  name=${BASH_REMATCH[5]}
  if [[ -z $name && ! -d $path ]]; then
    fail "Missing target directory: $path"
  fi
  if [[ -z $group ]]; then
    for group in packages scripts dotfiles; do
      run_target "$profile/$group"
    done
  elif [[ $group == dotfiles ]]; then
    if [[ -n $name ]]; then
      [[ -d $path ]] || fail "Unknown Stow package: $path"
      stow_packages "$profile/$group" "$path"
    else
      stow_packages "$path" "$path"/*/
    fi
  elif [[ $group == scripts && -n $name && $name != *.sh && -f $path ]]; then
    install_command "$path"
  elif [[ $group == scripts && -n $name && -f $path.py ]]; then
    install_command "$path.py"
  elif [[ -n $name ]]; then
    script=${path%.sh}.sh
    [[ -f $script ]] || fail "Unknown script: $script"
    run_script "$script"
  else
    if [[ $group == scripts ]]; then
      for script in "$path"/*; do
        if [[ -f $script && -x $script && $script != *.sh ]]; then
          install_command "$script"
        fi
      done
    fi
    for script in "$path"/*.sh; do
      [[ -f $script ]] && run_script "$script"
    done
  fi
}

# Reset traversal state between validation and execution. Only deployment
# contributes to the summary, including when a later operation fails.
for mode in preflight deploy; do
  state=()
  command_sources=()
  for target in "${targets[@]}"; do
    run_target "$target"
  done
done
