#!/bin/bash
# slate guest setup, run as root inside the proot container.
set -Eeuo pipefail

: "${SLATE_USER:?SLATE_USER is required}"
: "${SLATE_DISTRO:?SLATE_DISTRO is required}"
: "${SLATE_PROFILE:=dev}"
: "${SLATE_RESOLUTION:=1920x1200}"
: "${SLATE_DPI:=120}"
: "${SLATE_GPU_MODE:=auto}"
: "${SLATE_WITH_DEV:=1}"

export SLATE_USER SLATE_DISTRO SLATE_PROFILE SLATE_RESOLUTION SLATE_DPI SLATE_GPU_MODE SLATE_WITH_DEV
export SLATE_PAYLOAD=/tmp/slate-payload
export SLATE_HOME="/home/$SLATE_USER"

if [[ ! -d $SLATE_PAYLOAD/guest || ! -d $SLATE_PAYLOAD/themes ]]; then
  echo "slate: payload not found at $SLATE_PAYLOAD" >&2
  exit 1
fi

case $SLATE_DISTRO in
  debian) # shellcheck source=setup-debian.sh
    source "$SLATE_PAYLOAD/guest/setup-debian.sh" ;;
  arch) # shellcheck source=setup-arch.sh
    source "$SLATE_PAYLOAD/guest/setup-arch.sh" ;;
  *) echo "slate: unsupported distro $SLATE_DISTRO" >&2; exit 1 ;;
esac

# shellcheck source=setup-common.sh
source "$SLATE_PAYLOAD/guest/setup-common.sh"

echo "slate: guest setup complete"
