#!/usr/bin/env bash
# slate: a lean Linux development desktop for unrooted Android tablets.
set -Eeuo pipefail

ROOT_DIR=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)
export ROOT_DIR

# shellcheck source=lib/common.sh
source "$ROOT_DIR/lib/common.sh"
# shellcheck source=lib/args.sh
source "$ROOT_DIR/lib/args.sh"
# shellcheck source=lib/detect.sh
source "$ROOT_DIR/lib/detect.sh"
# shellcheck source=lib/phases.sh
source "$ROOT_DIR/lib/phases.sh"

main() {
  parse_args "$@"
  detect_all

  info "slate installer"
  resolved_config
  echo
  print_detection
  echo

  preflight
  echo

  # The order matters: Termux packages and Android settings first, then the
  # guest, then user-level tooling and dotfiles, then the launcher.
  phase_termux
  phase_android
  phase_distro
  phase_guest
  phase_dev
  phase_dotfiles
  phase_launcher
  phase_verify
}

main "$@"
