#!/usr/bin/env bash
set -euo pipefail

script=$(realpath "${BASH_SOURCE[0]}")
root=$(dirname "$(dirname "$(dirname "$script")")")

fail() { echo "fos: $*" >&2; exit 1; }
usage() {
  cat <<'HELP'
Usage: fos add -n NAME -p PROFILE [OPTIONS] -- COMMAND [ARG ...]

  -n, --name NAME       Package name, with or without .sh
  -p, --profile PROFILE core, personal or work
  -d, --depends PACKAGE One prerequisite per flag. Repeat for more.
                        Use a name in this profile or a path like core/packages/rust.
  -i, --install         Run the saved package and its dependencies via install.sh
  -s, --shell           Save one quoted Bash expression, including pipes or redirects
  -h, --help            Show this help
  --                    End fos options. Everything after this belongs to the command.

Examples:
  fos add -n bat -p core -- sudo dnf install bat -y
  fos add -n stremio -p personal -d core/packages/flatpak -i -- flatpak install -y flathub com.stremio.Stremio
  fos add -n tools -p core -d rust -d nvm -s -- 'echo "Ready" | wc -c'

Without --, the first command word starts the command. Quote pipelines with -s.
HELP
}

# install.sh runs this file without arguments during the scripts phase.
if [[ $# == 0 && ${0##*/} == fos.sh ]]; then
  bin=$HOME/.local/bin
  mkdir -p "$bin"
  if [[ ! -L $bin/fos || ! $bin/fos -ef $script ]]; then
    ln -sT "$script" "$bin/fos"
  fi
  echo "Installed $bin/fos"
  exit 0
fi

case ${1:-} in
  add) shift ;;
  ''|-h|--help) usage; exit 0 ;;
  *) fail "Unknown command '$1'. See fos --help." ;;
esac

name=''
profile=''
shell_mode=false
install=false
requested=()
while (( $# )); do
  case $1 in
    -n|--name|-p|--profile|-d|--depends)
      [[ -n ${2:-} && $2 != -* ]] || fail "Missing value for $1"
      case $1 in
        -n|--name) name=$2 ;;
        -p|--profile) profile=$2 ;;
        -d|--depends) requested+=("$2") ;;
      esac
      shift 2 ;;
    -i|--install) install=true; shift ;;
    -s|--shell) shell_mode=true; shift ;;
    --) shift; break ;;
    -h|--help) usage; exit 0 ;;
    -*) fail "Unknown option: $1" ;;
    *) break ;;
  esac
done

name=${name%.sh}
[[ $name =~ ^[[:alnum:]_][[:alnum:]_.+-]*$ ]] || fail "Provide a valid --name"
[[ $profile =~ ^(core|personal|work)$ ]] || fail "Choose --profile core, personal or work"
[[ -n ${1:-} ]] || fail "Provide a command to save"

# Canonical paths make "rust", "rust.sh" and "core/packages/rust" equivalent in core.
declare -A seen=()
dependencies=()
targets=()
for dep in "${requested[@]}"; do
  dep=${dep%.sh}
  [[ $dep =~ ^((core|personal|work)/packages/)?[[:alnum:]_][[:alnum:]_.+-]*$ ]] ||
    fail "Invalid dependency: $dep"
  if [[ $dep != */* ]]; then dep=$profile/packages/$dep; fi
  [[ $dep != "$profile/packages/$name" ]] || fail "A package cannot depend on itself: $dep"
  [[ -z ${seen[$dep]:-} ]] || continue
  seen[$dep]=1
  targets+=("$dep")
  dependencies+=("${dep#"$profile/packages/"}")
done

# Reuse the installer's dependency traversal before publishing the new script.
if (( ${#targets[@]} )); then
  "$root/install.sh" --dry "${targets[@]}" >/dev/null || fail "Dependency validation failed"
fi

dir=$root/$profile/packages
mkdir -p "$dir"
file=$dir/$name.sh
tmp=$(mktemp "$dir/.fos.XXXXXXXX")
trap 'rm -f -- "$tmp"' EXIT
# Preserve argument boundaries without executing the supplied command.
{
  printf '#!/usr/bin/env bash\n'
  if (( ${#dependencies[@]} )); then
    printf '# depends: %s\n' "${dependencies[*]}"
  fi
  printf '\n'
  if $shell_mode; then
    [[ $# == 1 ]] || fail "--shell requires one quoted Bash command"
    printf '%s\n' "$1"
  else
    printf '%q' "$1"
    shift
    for arg in "$@"; do printf ' %q' "$arg"; done
    printf '\n'
  fi
} > "$tmp"
bash -n "$tmp"
chmod 644 "$tmp"
if [[ -f $file && ! -L $file ]] && cmp -s "$tmp" "$file"; then
  echo "Already up to date: $file" >&2
else
  # Publish the complete script only if the destination is still free.
  ln -T "$tmp" "$file" || fail "Could not create $file. Existing files are preserved."
  echo "Created $file" >&2
fi

if $install; then
  "$root/install.sh" "$profile/packages/$name"
fi
