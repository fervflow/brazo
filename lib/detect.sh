#!/usr/bin/env bash
# shellcheck shell=bash
#
# Host and device detection. Everything here is read-only.

SLATE_IS_TERMUX=0
SLATE_IS_ANDROID=0
SLATE_ARCH=unknown
SLATE_ANDROID_API=unknown
SLATE_PAGE_SIZE=unknown
SLATE_FREE_GB=unknown
SLATE_HAS_X11_APP=0
SLATE_HAS_WIDGET_APP=0
SLATE_HAS_KGSL=0
SLATE_PD_VERSION=unknown
SLATE_PD_MAJOR=0
SLATE_PD_MINOR=0

detect_all() {
  SLATE_ARCH=$(uname -m 2>/dev/null || printf unknown)

  if [[ -n ${TERMUX_VERSION:-} ]] || { [[ -n ${PREFIX:-} ]] && [[ -x ${PREFIX:-}/bin/pkg ]]; }; then
    SLATE_IS_TERMUX=1
  fi

  if have getprop; then
    SLATE_IS_ANDROID=1
    SLATE_ANDROID_API=$(getprop ro.build.version.sdk 2>/dev/null || printf unknown)
  fi

  if have getconf; then
    SLATE_PAGE_SIZE=$(getconf PAGESIZE 2>/dev/null || printf unknown)
  fi

  if have df; then
    SLATE_FREE_GB=$(df -Pk "${HOME:-/}" 2>/dev/null | awk 'NR==2 { printf "%.1f", $4/1024/1024 }')
    [[ -n $SLATE_FREE_GB ]] || SLATE_FREE_GB=unknown
  fi

  if have cmd && cmd package path com.termux.x11 >/dev/null 2>&1; then
    SLATE_HAS_X11_APP=1
  elif have pm && pm path com.termux.x11 >/dev/null 2>&1; then
    SLATE_HAS_X11_APP=1
  fi

  if have cmd && cmd package path com.termux.widget >/dev/null 2>&1; then
    SLATE_HAS_WIDGET_APP=1
  elif have pm && pm path com.termux.widget >/dev/null 2>&1; then
    SLATE_HAS_WIDGET_APP=1
  fi

  if [[ -r /dev/kgsl-3d0 && -w /dev/kgsl-3d0 ]]; then
    SLATE_HAS_KGSL=1
  fi

  if have proot-distro; then
    SLATE_PD_VERSION=$(proot-distro --version 2>/dev/null | head -1 | grep -oE '[0-9]+\.[0-9]+\.[0-9]+' | head -1)
    [[ -n $SLATE_PD_VERSION ]] || SLATE_PD_VERSION=unknown
    if [[ $SLATE_PD_VERSION =~ ^([0-9]+)\.([0-9]+)\.([0-9]+)$ ]]; then
      SLATE_PD_MAJOR=${BASH_REMATCH[1]}
      SLATE_PD_MINOR=${BASH_REMATCH[2]}
    fi
  fi
}

pd_is_modern() {
  (( SLATE_PD_MAJOR > 5 || (SLATE_PD_MAJOR == 5 && SLATE_PD_MINOR >= 11) ))
}

phantom_state() {
  local global property
  global=unknown
  property=unknown

  if have settings; then
    global=$(settings get global settings_enable_monitor_phantom_procs 2>/dev/null || printf unknown)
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
arch:          $SLATE_ARCH
termux:        $([[ $SLATE_IS_TERMUX == 1 ]] && printf yes || printf no)
android:       $([[ $SLATE_IS_ANDROID == 1 ]] && printf yes || printf no) (API $SLATE_ANDROID_API)
page size:     $SLATE_PAGE_SIZE
free space:    $SLATE_FREE_GB GiB
Termux:X11 app:$([[ $SLATE_HAS_X11_APP == 1 ]] && printf ' yes' || printf ' no')
Termux widget: $([[ $SLATE_HAS_WIDGET_APP == 1 ]] && printf yes || printf no)
KGSL node:     $([[ $SLATE_HAS_KGSL == 1 ]] && printf '/dev/kgsl-3d0' || printf none)
proot-distro:  $SLATE_PD_VERSION
phantom:       $(phantom_state)
EOF
}
