#!/usr/bin/env bash
# depends: base

get_latest_go_version() {
  local version

  version="$(curl -s https://go.dev/VERSION?m=text 2>/dev/null | head -1)"
  if [[ $version == go* ]]; then
    echo "${version#go}"
    return
  fi

  version=$(curl -s https://api.github.com/repos/golang/go/releases/latest 2>/dev/null | grep -o '"tag_name": "[^"]*' | cut -d'"' -f4)
  if [[ $version == go* ]]; then
    echo "${version#go}"
    return
  fi

  echo "Could not determine latest Go version" >&2
  exit 1
}

get_arch() {
  local arch
  arch=$(uname -m)
  case $arch in
  x86_64) echo "amd64" ;;
  aarch64 | arm64) echo "arm64" ;;
  armv7l) echo "armv6l" ;;
  *)
    echo "Unsupported architecture: $arch" >&2; exit 1
    ;;
  esac
}

get_os() {
  local os
  os=$(uname -s | tr '[:upper:]' '[:lower:]')
  case $os in
  linux | darwin) echo "$os" ;;
  *)
    echo "Unsupported OS: $os" >&2; exit 1
    ;;
  esac
}

sudo dnf install golangci-lint -y

[[ ! -x /usr/local/go/bin/go ]] || exit 0
if [[ -e /usr/local/go ]]; then
  echo "Incomplete Go installation at /usr/local/go. Inspect it before retrying." >&2
  exit 1
fi
GO_VERSION=$(get_latest_go_version)
ARCH=$(get_arch)
OS=$(get_os)
echo -e "\nInstalling Go version: $GO_VERSION on $OS $ARCH\n"

archive=$(mktemp)
trap 'rm -f -- "$archive"' EXIT
curl -fL "https://go.dev/dl/go${GO_VERSION}.${OS}-${ARCH}.tar.gz" -o "$archive"

sudo tar -C /usr/local -xzf "$archive"
