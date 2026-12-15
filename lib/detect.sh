#!/usr/bin/env bash
# shellcheck shell=bash
#
# Host and device detection. Everything here is read-only.

BRAZO_IS_TERMUX=0
BRAZO_IS_ANDROID=0
BRAZO_ARCH=unknown
BRAZO_ANDROID_API=unknown
BRAZO_PAGE_SIZE=unknown
BRAZO_FREE_GB=unknown
BRAZO_HAS_X11_APP=0
BRAZO_HAS_WIDGET_APP=0
BRAZO_HAS_KGSL=0
BRAZO_PD_VERSION=unknown
BRAZO_PD_MAJOR=0
BRAZO_PD_MINOR=0
BRAZO_PROOT_VERSION=unknown
BRAZO_PROOT_MIN_VERSION=5.1.107.104

detect_all() {
  BRAZO_ARCH=$(uname -m 2>/dev/null || printf unknown)

  if [[ -n ${TERMUX_VERSION:-} ]] || { [[ -n ${PREFIX:-} ]] && [[ -x ${PREFIX:-}/bin/pkg ]]; }; then
    BRAZO_IS_TERMUX=1
  fi

  if have getprop; then
    BRAZO_IS_ANDROID=1
    BRAZO_ANDROID_API=$(getprop ro.build.version.sdk 2>/dev/null || printf unknown)
  fi

  if have getconf; then
    BRAZO_PAGE_SIZE=$(getconf PAGESIZE 2>/dev/null || getconf PAGE_SIZE 2>/dev/null || printf unknown)
  fi

  if have df; then
    BRAZO_FREE_GB=$(df -Pk "${HOME:-/}" 2>/dev/null | awk 'NR==2 { printf "%.1f", $4/1024/1024 }')
    [[ -n $BRAZO_FREE_GB ]] || BRAZO_FREE_GB=unknown
  fi

  if have cmd && cmd package path com.termux.x11 >/dev/null 2>&1; then
    BRAZO_HAS_X11_APP=1
  elif have pm && pm path com.termux.x11 >/dev/null 2>&1; then
    BRAZO_HAS_X11_APP=1
  fi

  if have cmd && cmd package path com.termux.widget >/dev/null 2>&1; then
    BRAZO_HAS_WIDGET_APP=1
  elif have pm && pm path com.termux.widget >/dev/null 2>&1; then
    BRAZO_HAS_WIDGET_APP=1
  fi

  if [[ -r /dev/kgsl-3d0 && -w /dev/kgsl-3d0 ]]; then
    BRAZO_HAS_KGSL=1
  fi

  if have proot-distro; then
    # proot-distro 5.11 has no --version command; the version is in help's footer.
    local pd_help
    pd_help=$(proot-distro help 2>&1 || true)
    BRAZO_PD_VERSION=$(printf '%s\n' "$pd_help" | grep -oE '[0-9]+\.[0-9]+\.[0-9]+' | head -1)
    [[ -n $BRAZO_PD_VERSION ]] || BRAZO_PD_VERSION=unknown
    if [[ $BRAZO_PD_VERSION =~ ^([0-9]+)\.([0-9]+)\.([0-9]+)$ ]]; then
      BRAZO_PD_MAJOR=${BASH_REMATCH[1]}
      BRAZO_PD_MINOR=${BASH_REMATCH[2]}
    fi
  fi

  if have proot; then
    BRAZO_PROOT_VERSION=$(proot --version 2>&1 |
      grep -oE '[0-9]+\.[0-9]+\.[0-9]+(\.[0-9]+)?' | head -1 || true)
    [[ -n $BRAZO_PROOT_VERSION ]] || BRAZO_PROOT_VERSION=unknown
  fi
}

pd_is_modern() {
  (( BRAZO_PD_MAJOR > 5 || (BRAZO_PD_MAJOR == 5 && BRAZO_PD_MINOR >= 11) ))
}

proot_is_current() {
  local first
  [[ $BRAZO_PROOT_VERSION =~ ^[0-9]+(\.[0-9]+)+$ ]] || return 1
  first=$(printf '%s\n%s\n' "$BRAZO_PROOT_MIN_VERSION" "$BRAZO_PROOT_VERSION" |
    sort -V | head -n1)
  [[ $first == "$BRAZO_PROOT_MIN_VERSION" ]]
}

phantom_state() {
  local global property
  global=unknown
  property=unknown

  local settings_bin=""
  if have settings; then
    settings_bin=$(command -v settings)
  elif [[ -x /system/bin/settings ]]; then
    settings_bin=/system/bin/settings
  fi
  if [[ -n $settings_bin ]]; then
    global=$("$settings_bin" get global settings_enable_monitor_phantom_procs 2>/dev/null || printf unknown)
  fi
  if have getprop; then
    property=$(getprop persist.sys.fflag.override.settings_enable_monitor_phantom_procs 2>/dev/null || printf unknown)
  fi
  printf 'global=%s property=%s' "$global" "$property"
}

dotfiles_is_local() {
  [[ $DOTFILES_SOURCE != auto && -d $DOTFILES_SOURCE ]]
}

dotfiles_is_url() {
  [[ $DOTFILES_SOURCE == http://* || $DOTFILES_SOURCE == https://* || $DOTFILES_SOURCE == git@* ]]
}

DOTFILES_RESOLVED=${DOTFILES_RESOLVED:-}
DOTFILES_IS_LOCAL=${DOTFILES_IS_LOCAL:-0}

resolve_dotfiles() {
  if (( ! WITH_DOTFILES )); then
    DOTFILES_RESOLVED=""
    return 0
  fi

  case $DOTFILES_SOURCE in
    auto)
      if [[ -d $HOME/Projects/dotfiles ]]; then
        DOTFILES_RESOLVED=$HOME/Projects/dotfiles
        DOTFILES_IS_LOCAL=1
      else
        DOTFILES_RESOLVED=https://github.com/fervflow/dotfiles.git
        DOTFILES_IS_LOCAL=0
      fi
      ;;
    *)
      DOTFILES_RESOLVED=$DOTFILES_SOURCE
      if [[ -d $DOTFILES_SOURCE ]]; then
        DOTFILES_IS_LOCAL=1
      else
        DOTFILES_IS_LOCAL=0
      fi
      ;;
  esac
}

print_detection() {
  cat <<EOF
arch:          $BRAZO_ARCH
termux:        $([[ $BRAZO_IS_TERMUX == 1 ]] && printf yes || printf no)
android:       $([[ $BRAZO_IS_ANDROID == 1 ]] && printf yes || printf no) (API $BRAZO_ANDROID_API)
page size:     $BRAZO_PAGE_SIZE
free space:    $BRAZO_FREE_GB GiB
Termux:X11 app:$([[ $BRAZO_HAS_X11_APP == 1 ]] && printf ' yes' || printf ' no')
Termux widget: $([[ $BRAZO_HAS_WIDGET_APP == 1 ]] && printf yes || printf no)
KGSL node:     $([[ $BRAZO_HAS_KGSL == 1 ]] && printf '/dev/kgsl-3d0' || printf none)
proot-distro:  $BRAZO_PD_VERSION
proot:         $BRAZO_PROOT_VERSION
phantom:       $(phantom_state)
EOF
}
