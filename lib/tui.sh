#!/usr/bin/env bash
# shellcheck shell=bash
#
# Small terminal UI helpers for the brazo installer.
#
# The wizard uses gum when it is available and a plain numbered-menu backend
# otherwise. The progress renderer only uses ANSI, so it also works without gum.

TUI_BACKEND=${TUI_BACKEND:-auto}
TUI_WIDTH=${TUI_WIDTH:-72}
TUI_ACTIVE=0
TUI_CHOOSE_STYLE=()
TUI_INPUT_STYLE=()
TUI_CONFIRM_STYLE=()

_tui_utf8() {
  (( ${BRAZO_ASCII:-0} )) && return 1
  case ${LC_ALL:-${LC_CTYPE:-${LANG:-}}} in
    *UTF-8*|*utf8*|*UTF8*) return 0 ;;
    *) return 1 ;;
  esac
}

if [[ -t 1 ]] && [[ -z ${NO_COLOR:-} || ${NO_COLOR:-} == 0 ]]; then
  TUI_ACCENT=$'\033[38;5;111m'
  TUI_SUCCESS=$'\033[38;5;151m'
  TUI_WARN=$'\033[38;5;223m'
  TUI_ERROR=$'\033[38;5;211m'
  TUI_MUTED=$'\033[38;5;243m'
  TUI_TEXT=$'\033[38;5;189m'
  TUI_BOLD=$'\033[1m'
  TUI_RESET=$'\033[0m'
else
  TUI_ACCENT=""
  TUI_SUCCESS=""
  TUI_WARN=""
  TUI_ERROR=""
  TUI_MUTED=""
  TUI_TEXT=""
  TUI_BOLD=""
  TUI_RESET=""
fi

if _tui_utf8; then
  TUI_SYM_SECTION='◆'
  TUI_SYM_OK='✓'
  TUI_SYM_WARN='⚠'
  TUI_SYM_ERROR='✗'
  TUI_SYM_ARROW='→'
  TUI_SYM_BULLET='•'
  TUI_SYM_PENDING='○'
  TUI_SYM_ACTIVE='●'
  TUI_RULE_CHAR='─'
  TUI_DOT='·'
  TUI_CURSOR='› '
  TUI_CHECK='✓ '
  TUI_UNCHECK='• '
else
  TUI_SYM_SECTION='*'
  TUI_SYM_OK='[ok]'
  TUI_SYM_WARN='[!]'
  TUI_SYM_ERROR='[x]'
  TUI_SYM_ARROW='->'
  TUI_SYM_BULLET='-'
  TUI_SYM_PENDING='[ ]'
  TUI_SYM_ACTIVE='[>]'
  TUI_RULE_CHAR='-'
  TUI_DOT='-'
  TUI_CURSOR='> '
  TUI_CHECK='[x] '
  TUI_UNCHECK='[ ] '
fi

_tui_gum() {
  # On Termux, libtermux-exec's LD_PRELOAD mangles gum's argv when bash execs
  # it. /system/bin/env drops the preload for this native binary only; gum
  # needs no termux-exec. On normal hosts this is just `gum`.
  if [[ -x /system/bin/env ]]; then
    /system/bin/env -u LD_PRELOAD gum "$@"
  else
    gum "$@"
  fi
}

tui_should_run() {
  [[ -t 0 && -t 1 && -t 2 ]] || return 1
  case $TUI_MODE in
    on) return 0 ;;
    off) return 1 ;;
  esac
  (( YES )) && return 1
  return 0
}

tui_init() {
  TUI_ACTIVE=1

  local cols=${COLUMNS:-0}
  if [[ $cols -eq 0 ]] && have tput; then
    cols=$(tput cols 2>/dev/null || printf 0)
  fi
  [[ $cols =~ ^[0-9]+$ ]] || cols=80
  (( cols > 80 )) && cols=80
  (( cols < 60 )) && cols=60
  TUI_WIDTH=$((cols - 8))

  if [[ $TUI_BACKEND == auto ]]; then
    if have gum; then
      TUI_BACKEND=gum
    else
      TUI_BACKEND=plain
    fi
  fi

  case $TUI_BACKEND in
    gum)
      if ! have gum; then
        warn "gum is not installed; using the plain wizard"
        TUI_BACKEND=plain
      else
        local gum_version
        gum_version=$(_tui_gum --version 2>/dev/null | head -1 || true)
        if [[ $gum_version != gum\ version* ]]; then
          warn "gum self-check failed; using the plain wizard"
          TUI_BACKEND=plain
        fi
      fi
      ;;
    plain) ;;
    *) warn "unknown TUI backend $TUI_BACKEND; using plain"; TUI_BACKEND=plain ;;
  esac

  TUI_CHOOSE_STYLE=()
  TUI_INPUT_STYLE=()
  TUI_CONFIRM_STYLE=()
  if [[ $TUI_BACKEND == gum && ${NO_COLOR:-0} == 0 ]]; then
    TUI_CHOOSE_STYLE=(
      --header.foreground 111
      --cursor.foreground 111
      --selected.foreground 151
    )
    TUI_INPUT_STYLE=(--prompt.foreground 111 --cursor.foreground 111)
    TUI_CONFIRM_STYLE=(
      --prompt.foreground 111
      --selected.background 111
      --selected.foreground 0
    )
  fi
}

tui_bootstrap() {
  case $TUI_BACKEND in
    plain) return 0 ;;
    gum)
      if have gum; then return 0; fi
      warn "gum is not installed; using the plain wizard"
      TUI_BACKEND=plain
      return 0
      ;;
  esac

  if have gum; then
    TUI_BACKEND=gum
    return 0
  fi

  if (( DRY_RUN )) || (( SKIP_TERMUX )) || ! have pkg; then
    TUI_BACKEND=plain
    return 0
  fi

  info "Installing gum for the interactive wizard"
  if run pkg install -y gum; then
    TUI_BACKEND=gum
  else
    warn "could not install gum; using the plain wizard"
    TUI_BACKEND=plain
  fi
}

tui_cleanup() {
  (( TUI_ACTIVE )) || return 0
  printf '\033[?25h' 2>/dev/null || true
}

tui_clear() {
  [[ -t 1 ]] && printf '\033[2J\033[H'
}

_tui_rule_text() {
  local width=${1:-$TUI_WIDTH} out=""
  local i
  for ((i = 0; i < width; i++)); do
    out+=$TUI_RULE_CHAR
  done
  printf '%s' "$out"
}

tui_header() {
  local title=$1 step=${2:-}
  tui_clear
  printf '\n  %s%sbrazo%s %s%s%s %s%s\n' \
    "$TUI_BOLD" "$TUI_ACCENT" "$TUI_RESET" \
    "$TUI_MUTED" "$TUI_DOT" "$TUI_RESET" "$title" "$TUI_RESET"
  if [[ -n $step ]]; then
    printf '  %s%s%s\n' "$TUI_MUTED" "$step" "$TUI_RESET"
  fi
  printf '  %s%s%s\n\n' "$TUI_MUTED" "$(_tui_rule_text)" "$TUI_RESET"
}

tui_section() {
  printf '\n  %s%s %s%s\n' "$TUI_ACCENT" "$TUI_SYM_SECTION" "$1" "$TUI_RESET"
}

tui_kv() {
  local label=$1 value=$2
  printf '  %-18s %s\n' "$label" "$value"
}

tui_kv_dim() {
  local label=$1 value=$2
  printf '  %-18s %s%s%s\n' "$label" "$TUI_MUTED" "$value" "$TUI_RESET"
}

tui_note() {
  printf '  %s%s %s%s\n' "$TUI_MUTED" "$TUI_SYM_BULLET" "$1" "$TUI_RESET"
}

tui_status() {
  local kind=$1 text=$2 color symbol
  case $kind in
    ok) color=$TUI_SUCCESS; symbol=$TUI_SYM_OK ;;
    warn) color=$TUI_WARN; symbol=$TUI_SYM_WARN ;;
    error) color=$TUI_ERROR; symbol=$TUI_SYM_ERROR ;;
    active) color=$TUI_ACCENT; symbol=$TUI_SYM_ACTIVE ;;
    pending) color=$TUI_MUTED; symbol=$TUI_SYM_PENDING ;;
    *) color=$TUI_TEXT; symbol=$TUI_SYM_BULLET ;;
  esac
  printf '  %s%s%s %s\n' "$color" "$symbol" "$TUI_RESET" "$text"
}

tui_footer() {
  local hint=${1:-}
  if [[ -z $hint ]]; then
    if _tui_utf8; then
      hint='↑/↓ move · enter select · esc cancel'
    else
      hint='up/down move - enter select - esc cancel'
    fi
  fi
  printf '\n  %s%s%s\n' "$TUI_MUTED" "$hint" "$TUI_RESET"
}

tui_pause() {
  printf '\n'
  read -r -p "  Press enter to continue " _ || true
}

_tui_plain_menu() {
  local header=$1
  shift
  local -a options=("$@")
  local i choice

  printf '  %s%s%s\n' "$TUI_MUTED" "$header" "$TUI_RESET" >&2
  for i in "${!options[@]}"; do
    printf '    %2d) %s\n' "$((i + 1))" "${options[$i]}" >&2
  done
  while :; do
    printf '  %sSelect [1-%d] (enter = 1, q = cancel): %s' \
      "$TUI_MUTED" "${#options[@]}" "$TUI_RESET" >&2
    read -r choice || return 1
    [[ $choice == q || $choice == Q ]] && return 1
    [[ -z $choice ]] && choice=1
    if [[ $choice =~ ^[0-9]+$ ]] && (( choice >= 1 && choice <= ${#options[@]} )); then
      printf '%s\n' "${options[$((choice - 1))]}"
      return 0
    fi
    printf '  %senter a number between 1 and %d%s\n' \
      "$TUI_WARN" "${#options[@]}" "$TUI_RESET" >&2
  done
}

tui_menu() {
  local header=$1
  shift
  (( $# )) || return 1

  if [[ $TUI_BACKEND == gum ]]; then
    local choice
    if ! choice=$(_tui_gum choose \
      --header "$header" \
      --height 14 \
      --cursor "$TUI_CURSOR" \
      --selected-prefix "$TUI_CHECK" \
      --unselected-prefix "$TUI_UNCHECK" \
      "${TUI_CHOOSE_STYLE[@]}" \
      "$@"); then
      return 1
    fi
    printf '%s\n' "$choice"
    return 0
  fi

  _tui_plain_menu "$header" "$@"
}

tui_input() {
  local header=$1 default=${2:-} placeholder=${3:-}
  local value

  if [[ $TUI_BACKEND == gum ]]; then
    if ! value=$(_tui_gum input \
      --header "$header" \
      --value "$default" \
      --placeholder "$placeholder" \
      --width "$TUI_WIDTH" \
      "${TUI_INPUT_STYLE[@]}"); then
      return 1
    fi
    printf '%s\n' "${value:-$default}"
    return 0
  fi

  ask "  $header" "$default"
}

tui_confirm() {
  local prompt=$1 default=${2:-yes}

  if [[ $TUI_BACKEND == gum ]]; then
    if [[ $default == yes ]]; then
      _tui_gum confirm --affirmative Yes --negative No \
        "${TUI_CONFIRM_STYLE[@]}" "$prompt"
    else
      _tui_gum confirm --default=false --affirmative Yes --negative No \
        "${TUI_CONFIRM_STYLE[@]}" "$prompt"
    fi
    return
  fi

  confirm "$prompt" "$default"
}
