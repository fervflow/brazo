#!/usr/bin/env bash
# brazo: a lean Linux development desktop for unrooted Android tablets.
set -Eeuo pipefail

ROOT_DIR=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)
export ROOT_DIR

# shellcheck source=lib/common.sh
source "$ROOT_DIR/lib/common.sh"
# shellcheck source=lib/args.sh
source "$ROOT_DIR/lib/args.sh"
# shellcheck source=lib/detect.sh
source "$ROOT_DIR/lib/detect.sh"
# shellcheck source=lib/tui.sh
source "$ROOT_DIR/lib/tui.sh"
# shellcheck source=lib/wizard.sh
source "$ROOT_DIR/lib/wizard.sh"
# shellcheck source=lib/phases.sh
source "$ROOT_DIR/lib/phases.sh"

start_logging() {
  local dir
  dir="$(state_dir)/logs"
  LOG_FILE=""
  if ! mkdir -p "$dir" 2>/dev/null; then
    warn "could not create the state directory; installation output will not be logged"
    INSTALL_START=$(date +%s)
    return 0
  fi

  LOG_FILE="$dir/install-$(timestamp).log"
  INSTALL_START=$(date +%s)
  if have tee; then
    exec > >(tee -a "$LOG_FILE") 2>&1
  else
    warn "tee is missing; installation output will not be logged"
    LOG_FILE=""
  fi
  trap 'on_exit' EXIT
}

on_exit() {
  local rc=$?
  if (( rc != 0 )) && [[ -n ${LOG_FILE:-} ]]; then
    printf '\n  %sInstallation stopped with exit %d.%s\n' "${TUI_ERROR:-$C_RED}" "$rc" "${TUI_RESET:-$C_RESET}" >&2
    printf '  Log: %s\n' "$LOG_FILE" >&2
  fi
  return 0
}

main() {
  parse_args "$@"
  if (( NO_COLOR )); then
    disable_colors
  fi
  detect_all

  local use_tui=0
  if (( DOTFILES_ONLY )); then
    load_session_defaults
    load_answers
  elif tui_should_run; then
    use_tui=1
    load_session_defaults
    load_answers
  fi
  resolve_defaults
  validate_config

  if (( DOTFILES_ONLY )); then
    preflight_required
    if ! container_exists; then
      die "container $NAME not found; install brazo first or pass --name NAME"
    fi
    start_logging
    info "brazo optional user layer"
    resolved_config
    echo
    post_dotfiles_begin
    post_install_dotfiles
    print_dotfiles_summary
    return 0
  fi

  if (( use_tui )); then
    preflight_required
    PREFLIGHT_QUIET=1
    preflight_soft
    tui_bootstrap
    tui_init
    trap 'tui_cleanup' EXIT

    if ! wizard_main; then
      tui_cleanup
      TUI_ACTIVE=0
      trap - EXIT
      ok "cancelled; nothing was changed"
      return 0
    fi

    tui_cleanup
    TUI_ACTIVE=0
    trap - EXIT

    # The wizard may have changed the distro or dotfiles source; refresh the
    # derived state before installing.
    PREFLIGHT_QUIET=1
    preflight_soft
    validate_config

    start_logging
    info "brazo installer"
    resolved_config
    echo
    ok "starting installation"
  else
    start_logging
    info "brazo installer"
    resolved_config
    echo
    preflight
  fi

  echo

  # Seven core platform phases. Dotfiles is never part of this sequence: it
  # runs below as an optional post-install user-layer step.
  run_phase "Termux packages" phase_termux
  run_phase "Android settings" phase_android
  run_phase "Guest distribution" phase_distro
  run_phase "Guest base setup" phase_guest
  run_phase "Toolchain" phase_toolchain
  run_phase "Launcher" phase_launcher
  run_phase "Verify" phase_verify

  if (( DRY_RUN )); then
    ok "brazo platform plan complete"
  else
    ok "brazo platform installed"
  fi

  if (( WITH_DOTFILES )); then
    post_dotfiles_begin
    post_install_dotfiles
  fi

  print_install_summary
}

main "$@"
