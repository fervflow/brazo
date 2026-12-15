#!/bin/bash
# brazo guest setup, run as root inside the proot container.
set -Eeuo pipefail

: "${BRAZO_USER:?BRAZO_USER is required}"
: "${BRAZO_DISTRO:?BRAZO_DISTRO is required}"
: "${BRAZO_PROFILE:=toolchain}"
: "${BRAZO_RESOLUTION:=1920x1200}"
: "${BRAZO_DPI:=120}"
: "${BRAZO_GPU_MODE:=auto}"
: "${BRAZO_THEME:=catppuccin}"
: "${BRAZO_WITH_TOOLCHAIN:=1}"

export BRAZO_USER BRAZO_DISTRO BRAZO_PROFILE BRAZO_RESOLUTION BRAZO_DPI BRAZO_GPU_MODE BRAZO_THEME BRAZO_WITH_TOOLCHAIN
export BRAZO_PAYLOAD=/opt/brazo-payload
export BRAZO_HOME="/home/$BRAZO_USER"

if [[ ! -d $BRAZO_PAYLOAD/guest || ! -d $BRAZO_PAYLOAD/themes ]]; then
  echo "brazo: payload not found at $BRAZO_PAYLOAD" >&2
  exit 1
fi

case $BRAZO_DISTRO in
  debian|debian-testing) # shellcheck source=setup-debian.sh
    source "$BRAZO_PAYLOAD/guest/setup-debian.sh" ;;
  arch) # shellcheck source=setup-arch.sh
    source "$BRAZO_PAYLOAD/guest/setup-arch.sh" ;;
  *) echo "brazo: unsupported distro $BRAZO_DISTRO" >&2; exit 1 ;;
esac

# shellcheck source=setup-common.sh
source "$BRAZO_PAYLOAD/guest/setup-common.sh"

echo "brazo: guest setup complete"
