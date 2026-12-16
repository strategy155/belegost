#!/bin/bash
#
# Sets up one user's elan command proxies, as rustup-init-gentoo does for
# dev-util/rustup.
#
# elan acts as a proxy when it is run under the name of a Lean tool. This
# script links those names in the user's elan directory to the elan that
# Portage installed, so it stays the one Portage updates.

set -euo pipefail

readonly ELAN_BINARY='/usr/bin/elan'
readonly ELAN_DIRECTORY="${ELAN_HOME:-${HOME}/.elan}"
# elan prepends this directory to the PATH of everything it runs, so the
# proxies have to be here.
readonly PROXY_DIRECTORY="${ELAN_DIRECTORY}/bin"
# TOOLS in upstream's src/elan-cli/self_update.rs, plus elan itself.
readonly -a PROXY_NAMES=(
  lean leanpkg leanchecker leanc leanmake lake lean-beam lean-beam-mcp elan
)
# Where Portage installs a Lean, and the name it gets as an elan toolchain.
readonly SYSTEM_ROOT='/usr'
readonly SYSTEM_TOOLCHAIN='gentoo'

usage() {
  cat <<EOF
Usage: elan-init-gentoo --symlink | --unsymlink | --help

  -s, --symlink    Link the Lean tool names in ${PROXY_DIRECTORY}
                   to ${ELAN_BINARY}. If Portage installed a Lean, make
                   it elan's default toolchain, named '${SYSTEM_TOOLCHAIN}'.
  -u, --unsymlink  Remove those links.
  -h, --help       Show this text.
EOF
}

# Links every proxy name to the system elan, then registers the system Lean.
symlink_proxies() {
  local name
  local path

  mkdir --parents "${PROXY_DIRECTORY}"
  for name in "${PROXY_NAMES[@]}"; do
    path="${PROXY_DIRECTORY}/${name}"
    if [[ -e "${path}" ]]; then
      echo "${path} already exists; run --unsymlink or remove it." >&2
      exit 1
    else
      ln --symbolic --verbose "${ELAN_BINARY}" "${path}"
    fi
  done

  if [[ -x "${SYSTEM_ROOT}/bin/lean" ]]; then
    # elan refuses to link a name it already has, so link only the first time.
    if [[ ! -e "${ELAN_DIRECTORY}/toolchains/${SYSTEM_TOOLCHAIN}" ]]; then
      "${ELAN_BINARY}" toolchain link "${SYSTEM_TOOLCHAIN}" "${SYSTEM_ROOT}"
    fi
    "${ELAN_BINARY}" default "${SYSTEM_TOOLCHAIN}"
  fi

  echo "Prepend ${PROXY_DIRECTORY} to your PATH to use the proxies."
}

# Removes the links that point to the system elan, and nothing else.
unsymlink_proxies() {
  local name
  local path

  for name in "${PROXY_NAMES[@]}"; do
    path="${PROXY_DIRECTORY}/${name}"
    if [[ "$(readlink "${path}")" == "${ELAN_BINARY}" ]]; then
      rm --verbose "${path}"
    fi
  done
}

main() {
  if [[ "${EUID}" -eq 0 ]]; then
    echo 'Run this as the user who will use elan, not as root.' >&2
    exit 1
  else
    case "${1:-}" in
      -s | --symlink) symlink_proxies ;;
      -u | --unsymlink) unsymlink_proxies ;;
      -h | --help) usage ;;
      *)
        usage >&2
        exit 1
        ;;
    esac
  fi
}

main "$@"
