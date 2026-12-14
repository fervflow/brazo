#!/usr/bin/env bash
# shellcheck shell=bash
#
# Shared helpers for the brazo installer.

if [[ -t 1 ]] && [[ -z ${NO_COLOR:-} || ${NO_COLOR:-} == 0 ]]; then
  C_RESET=$'\033[0m'
  C_BOLD=$'\033[1m'
  C_BLUE=$'\033[1;34m'
  C_GREEN=$'\033[1;32m'
  C_YELLOW=$'\033[1;33m'
  C_RED=$'\033[1;31m'
  C_DIM=$'\033[2m'
else
  C_RESET=""
  C_BOLD=""
  C_BLUE=""
  C_GREEN=""
  C_YELLOW=""
  C_RED=""
  C_DIM=""
fi

disable_colors() {
  export NO_COLOR=1
  C_RESET=""
  C_BOLD=""
  C_BLUE=""
  C_GREEN=""
  C_YELLOW=""
  C_RED=""
  C_DIM=""
  TUI_ACCENT=""
  TUI_SUCCESS=""
  TUI_WARN=""
  TUI_ERROR=""
  TUI_MUTED=""
  TUI_TEXT=""
  TUI_BOLD=""
  TUI_RESET=""
}

DRY_RUN=${DRY_RUN:-0}
NO_COLOR=${NO_COLOR:-0}
YES=${YES:-0}
FORCE=${FORCE:-0}
VERBOSE=${VERBOSE:-0}
SKIP_TERMUX=${SKIP_TERMUX:-0}
SKIP_ANDROID=${SKIP_ANDROID:-0}
RECREATE=${RECREATE:-0}
WARN_COUNT=${WARN_COUNT:-0}
ERROR_COUNT=${ERROR_COUNT:-0}

log() { printf '%s\n' "$*"; }
info() {
  printf '%s%s%s %s\n' \
    "${TUI_ACCENT:-$C_BLUE}" "${TUI_SYM_SECTION:-==>}" "${TUI_RESET:-$C_RESET}" "$*"
}
ok() {
  printf '%s%s%s %s\n' \
    "${TUI_SUCCESS:-$C_GREEN}" "${TUI_SYM_OK:-OK}" "${TUI_RESET:-$C_RESET}" "$*"
}
warn() {
  WARN_COUNT=$((WARN_COUNT + 1))
  printf '%s%s%s %s\n' \
    "${TUI_WARN:-$C_YELLOW}" "${TUI_SYM_WARN:-WARN}" "${TUI_RESET:-$C_RESET}" "$*" >&2
}
error() {
  ERROR_COUNT=$((ERROR_COUNT + 1))
  printf '%s%s%s %s\n' \
    "${TUI_ERROR:-$C_RED}" "${TUI_SYM_ERROR:-ERROR}" "${TUI_RESET:-$C_RESET}" "$*" >&2
}
detail() {
  printf '  %s%s%s %s\n' \
    "${TUI_MUTED:-$C_DIM}" "${TUI_SYM_BULLET:-•}" "${TUI_RESET:-$C_RESET}" "$*"
}
die() { error "$*"; exit 1; }

have() { command -v -- "$1" >/dev/null 2>&1; }

run() {
  if (( DRY_RUN )); then
    printf '%s[plan]%s' "$C_DIM" "$C_RESET"
    printf ' %q' "$@"
    printf '\n'
    return 0
  fi
  if (( VERBOSE )); then
    printf '+'
    printf ' %q' "$@"
    printf '\n'
  fi
  "$@"
}

run_shell() {
  local cmd=$1
  if (( DRY_RUN )); then
    printf '%s[plan]%s %s\n' "$C_DIM" "$C_RESET" "$cmd"
    return 0
  fi
  if (( VERBOSE )); then printf '+ %s\n' "$cmd"; fi
  bash -lc "$cmd"
}

confirm() {
  local prompt=$1 default=${2:-no} reply
  if (( YES )); then return 0; fi
  if [[ ! -t 0 ]]; then return 1; fi
  if [[ $default == yes ]]; then prompt+=" [Y/n] "; else prompt+=" [y/N] "; fi
  read -r -p "$prompt" reply || return 1
  reply=${reply:-$default}
  case $reply in y|Y|yes|YES) return 0 ;; *) return 1 ;; esac
}

ask() {
  local prompt=$1 default=${2:-} reply
  if [[ ! -t 0 ]]; then printf '%s\n' "$default"; return 0; fi
  if [[ -n $default ]]; then
    read -r -p "$prompt [$default] " reply || reply=""
    printf '%s\n' "${reply:-$default}"
  else
    read -r -p "$prompt " reply || reply=""
    printf '%s\n' "$reply"
  fi
}

timestamp() { date +%Y%m%d-%H%M%S; }

state_dir() {
  printf '%s' "${BRAZO_STATE_DIR:-${XDG_STATE_HOME:-$HOME/.local/state}/brazo}"
}

cache_dir() {
  printf '%s' "${BRAZO_CACHE_DIR:-${XDG_CACHE_HOME:-$HOME/.cache}/brazo}"
}

ensure_state() {
  local dir
  dir=$(state_dir)
  run mkdir -p -- "$dir" "$(cache_dir)"
}

backup_file() {
  local path=$1 dir dest
  [[ -e $path || -L $path ]] || return 0
  dir="$(state_dir)/backups/$(timestamp)"
  dest="$dir/${path#/}"
  run mkdir -p -- "$(dirname -- "$dest")"
  run cp -a -- "$path" "$dest"
  LAST_BACKUP=$dest
  printf '%s\n' "$dest"
}

write_file_if_changed() {
  local target=$1 tmp
  tmp=$(mktemp)
  cat > "$tmp"
  if [[ -f $target ]] && cmp -s -- "$tmp" "$target"; then
    rm -f -- "$tmp"
    ok "$target (unchanged)"
    return 0
  fi
  if [[ -e $target || -L $target ]]; then
    backup_file "$target" >/dev/null || true
  fi
  run mkdir -p -- "$(dirname -- "$target")"
  run cp -- "$tmp" "$target"
  rm -f -- "$tmp"
  ok "$target"
}
