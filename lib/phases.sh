#!/usr/bin/env bash
# shellcheck shell=bash
#
# Installer phases. Each phase is idempotent and safe to re-run.

PHASE_TOTAL=7
PHASE_INDEX=0
INSTALL_START=${INSTALL_START:-0}
DOTFILES_POST_STATUS=${DOTFILES_POST_STATUS:-skipped}

format_duration() {
  local seconds=${1:-0}
  if (( seconds < 60 )); then
    printf '%ds' "$seconds"
  else
    printf '%dm %02ds' "$((seconds / 60))" "$((seconds % 60))"
  fi
}

phase_begin() {
  local label=$1
  PHASE_INDEX=$((PHASE_INDEX + 1))
  printf '\n  %s%s%s %s[%d/%d]%s %s%s%s\n' \
    "${TUI_ACCENT:-$C_BLUE}" "${TUI_SYM_ACTIVE:-●}" "${TUI_RESET:-$C_RESET}" \
    "${TUI_MUTED:-$C_DIM}" "$PHASE_INDEX" "$PHASE_TOTAL" "${TUI_RESET:-$C_RESET}" \
    "${TUI_BOLD:-$C_BOLD}" "$label" "${TUI_RESET:-$C_RESET}"
}

phase_done() {
  local label=$1 seconds=$2 warnings=$3
  if (( warnings > 0 )); then
    printf '  %s%s%s %s %s(%s, %d warning%s)%s\n' \
      "${TUI_WARN:-$C_YELLOW}" "${TUI_SYM_WARN:-WARN}" "${TUI_RESET:-$C_RESET}" \
      "$label" "${TUI_MUTED:-$C_DIM}" "$(format_duration "$seconds")" \
      "$warnings" "$([[ $warnings == 1 ]] && printf '' || printf 's')" \
      "${TUI_RESET:-$C_RESET}"
  else
    printf '  %s%s%s %s %s(%s)%s\n' \
      "${TUI_SUCCESS:-$C_GREEN}" "${TUI_SYM_OK:-OK}" "${TUI_RESET:-$C_RESET}" \
      "$label" "${TUI_MUTED:-$C_DIM}" "$(format_duration "$seconds")" \
      "${TUI_RESET:-$C_RESET}"
  fi
}

run_phase() {
  local label=$1 started warn_before elapsed rc
  shift
  started=$(date +%s)
  warn_before=$WARN_COUNT
  phase_begin "$label"

  if "$@"; then
    elapsed=$(( $(date +%s) - started ))
    phase_done "$label" "$elapsed" "$((WARN_COUNT - warn_before))"
  else
    rc=$?
    elapsed=$(( $(date +%s) - started ))
    printf '  %s%s%s %s %s(failed after %s)%s\n' \
      "${TUI_ERROR:-$C_RED}" "${TUI_SYM_ERROR:-ERROR}" "${TUI_RESET:-$C_RESET}" \
      "$label" "${TUI_MUTED:-$C_DIM}" "$(format_duration "$elapsed")" \
      "${TUI_RESET:-$C_RESET}" >&2
    return "$rc"
  fi
}

post_dotfiles_begin() {
  printf '\n  %s%s%s %sOptional post-install: dotfiles%s\n' \
    "${TUI_ACCENT:-$C_BLUE}" "${TUI_SYM_SECTION:-◆}" "${TUI_RESET:-$C_RESET}" \
    "${TUI_BOLD:-$C_BOLD}" "${TUI_RESET:-$C_RESET}"
}

dotfiles_post_status_label() {
  case ${DOTFILES_POST_STATUS:-skipped} in
    ok) printf 'applied' ;;
    failed) printf 'needs attention' ;;
    dry-run) printf 'planned (dry run)' ;;
    *) printf 'not requested' ;;
  esac
}

print_dotfiles_summary() {
  local elapsed=$(( $(date +%s) - ${INSTALL_START:-$(date +%s)} ))
  local warnings=$WARN_COUNT

  printf '\n  %s%s%s %s\n' \
    "$([[ $DOTFILES_POST_STATUS == failed ]] && printf '%s' "${TUI_WARN:-$C_YELLOW}" || printf '%s' "${TUI_SUCCESS:-$C_GREEN}")" \
    "$([[ $DOTFILES_POST_STATUS == failed ]] && printf '%s' "${TUI_SYM_WARN:-WARN}" || printf '%s' "${TUI_SYM_OK:-OK}")" \
    "${TUI_RESET:-$C_RESET}" \
    "dotfiles post-install: $(dotfiles_post_status_label)"
  printf '  %s%s%s\n' \
    "${TUI_MUTED:-$C_DIM}" \
    "$(format_duration "$elapsed") · ${warnings} warning$([[ $warnings == 1 ]] && printf '' || printf 's')" \
    "${TUI_RESET:-$C_RESET}"
  if [[ -n ${LOG_FILE:-} ]]; then
    printf '  %slog  %s%s\n' "${TUI_MUTED:-$C_DIM}" "$LOG_FILE" "${TUI_RESET:-$C_RESET}"
  fi
}

print_install_summary() {
  local elapsed=$(( $(date +%s) - ${INSTALL_START:-$(date +%s)} ))
  local warnings=$WARN_COUNT
  if declare -p WIZ_WARNINGS >/dev/null 2>&1 && (( ${#WIZ_WARNINGS[@]} )); then
    warnings=$((warnings + ${#WIZ_WARNINGS[@]}))
  fi

  printf '\n  %s%s%s %s\n' \
    "${TUI_SUCCESS:-$C_GREEN}" "${TUI_SYM_OK:-OK}" "${TUI_RESET:-$C_RESET}" \
    "$([[ $DRY_RUN == 1 ]] && printf 'dry run complete; nothing was changed' || printf 'brazo installed')"
  printf '  %s%s%s\n' \
    "${TUI_MUTED:-$C_DIM}" \
    "$(format_duration "$elapsed") · ${warnings} warning$([[ $warnings == 1 ]] && printf '' || printf 's')" \
    "${TUI_RESET:-$C_RESET}"

  printf '  %suser layer   %s%s\n' \
    "${TUI_MUTED:-$C_DIM}" "$(dotfiles_post_status_label)" "${TUI_RESET:-$C_RESET}"

  if [[ -n ${LOG_FILE:-} ]]; then
    printf '  %slog  %s%s\n' "${TUI_MUTED:-$C_DIM}" "$LOG_FILE" "${TUI_RESET:-$C_RESET}"
  fi

  if (( DRY_RUN )); then
    printf '\n  %sRemove --dry-run to install.%s\n' \
      "${TUI_MUTED:-$C_DIM}" "${TUI_RESET:-$C_RESET}"
    return 0
  fi

  printf '\n  %sNext:%s\n' "${TUI_BOLD:-$C_BOLD}" "${TUI_RESET:-$C_RESET}"
  printf '    1. Add Termux:Widget to the home screen.\n'
  printf '    2. Tap Brazo to start the desktop.\n'
  printf '    3. Use Brazo-SAFE if KGSL is unstable.\n'
  if (( WITH_DOTFILES )); then
    printf '    4. In the guest: cd ~/dotfiles && ./dotfiles status\n'
  else
    printf '    4. Optional user layer: ./install.sh --dotfiles-only\n'
  fi
}

container_exists() {
  proot-distro list -q 2>/dev/null | grep -qx -- "$NAME"
}

run_guest() {
  local user=$1
  shift
  if (( DRY_RUN )); then
    printf '%s[plan]%s proot-distro login %q --user %q --shared-tmp --' "$C_DIM" "$C_RESET" "$NAME" "$user"
    printf ' %q' "$@"
    printf '\n'
    return 0
  fi
  proot-distro login "$NAME" --user "$user" --shared-tmp -- "$@"
}

run_guest_shell() {
  local user=$1 cmd=$2
  if (( DRY_RUN )); then
    printf '%s[plan]%s proot-distro login %q --user %q --shared-tmp -- /bin/bash -lc %q\n' \
      "$C_DIM" "$C_RESET" "$NAME" "$user" "$cmd"
    return 0
  fi
  proot-distro login "$NAME" --user "$user" --shared-tmp -- /bin/bash -lc "$cmd"
}

PREFLIGHT_WARNINGS=()
PREFLIGHT_QUIET=${PREFLIGHT_QUIET:-0}

add_preflight_warning() {
  PREFLIGHT_WARNINGS+=("$1")
  (( PREFLIGHT_QUIET )) || warn "$1"
}

preflight_required() {
  if [[ ${BRAZO_TEST_MODE:-0} != 1 ]]; then
    (( BRAZO_IS_TERMUX )) || die "run this installer inside Termux (GitHub build), not on a desktop host"

    case $BRAZO_ARCH in
      aarch64|arm64) ;;
      *) die "ARM64 is required; found $BRAZO_ARCH" ;;
    esac

    if [[ $BRAZO_ANDROID_API =~ ^[0-9]+$ ]] && (( BRAZO_ANDROID_API < 31 )); then
      die "Android 12 (API 31) or newer is required; found API $BRAZO_ANDROID_API"
    fi

    if (( ! BRAZO_HAS_X11_APP )); then
      die "Termux:X11 is not installed. Install termux-x11-sharedUid-release.apk from https://github.com/termux/termux-x11/releases/tag/nightly"
    fi

    if ! have proot-distro; then
      die "proot-distro is missing; run: pkg install proot-distro"
    fi
  fi
}

preflight_soft() {
  PREFLIGHT_WARNINGS=()

  if [[ $BRAZO_PAGE_SIZE != unknown ]] && (( BRAZO_PAGE_SIZE != 4096 )); then
    add_preflight_warning "kernel page size is $BRAZO_PAGE_SIZE, not 4096; some tools (llama.cpp pager, some proot paths) may fail"
  fi

  local min_gb=8
  [[ $DISTRO == arch ]] && min_gb=9
  if [[ $BRAZO_FREE_GB != unknown ]]; then
    if awk -v f="$BRAZO_FREE_GB" -v m="$min_gb" 'BEGIN { exit !(f < m) }'; then
      add_preflight_warning "only ${BRAZO_FREE_GB} GiB free; ${min_gb} GiB recommended"
    fi
  fi

  if [[ ${BRAZO_TEST_MODE:-0} != 1 ]] && (( ! BRAZO_HAS_WIDGET_APP )); then
    add_preflight_warning "Termux:Widget is not installed; the home-screen shortcuts will not work"
  fi

  if [[ $BRAZO_PD_VERSION == unknown ]]; then
    add_preflight_warning "could not read the proot-distro version; commands may need adjusting"
  elif ! pd_is_modern; then
    add_preflight_warning "proot-distro $BRAZO_PD_VERSION is older than 5.11; the Arch tarball path needs a modern version"
  fi

  if have proot; then
    if [[ $BRAZO_PROOT_VERSION == unknown ]]; then
      add_preflight_warning "could not read the proot version; run pkg upgrade so it is at least $BRAZO_PROOT_MIN_VERSION"
    elif ! proot_is_current; then
      add_preflight_warning "proot $BRAZO_PROOT_VERSION is older than $BRAZO_PROOT_MIN_VERSION; run pkg upgrade to stop unnecessary syscall traps under proot-distro"
    fi
  fi

  if (( ! BRAZO_HAS_KGSL )); then
    add_preflight_warning "no usable /dev/kgsl-3d0; the session will use llvmpipe"
  fi

  local phantom
  phantom=$(phantom_state)
  case $phantom in
    *global=false*|*property=false*) ;;
    *) add_preflight_warning "Android phantom-process restriction may still be active ($phantom); set the global setting (see README)" ;;
  esac

  resolve_dotfiles
}

preflight_report() {
  local warning
  print_detection
  if (( ${#PREFLIGHT_WARNINGS[@]} )); then
    printf '\n'
    for warning in "${PREFLIGHT_WARNINGS[@]}"; do
      warn "$warning"
    done
  fi
  ok "preflight complete"
}

preflight() {
  info "Preflight"
  preflight_required
  preflight_soft
  preflight_report
}

phase_termux() {
  if (( SKIP_TERMUX )); then
    ok "Termux package phase skipped"
    return 0
  fi

  run pkg update -y
  run pkg install -y x11-repo
  run pkg install -y termux-x11-nightly proot-distro pulseaudio proot
  # proot 5.1.107.104 fixes kompat over-trapping when proot-distro passes
  # --kernel-release; upgrade only proot instead of the whole Termux system.
  run apt-get install -y --only-upgrade proot
  run pkg install -y git curl wget tar unzip xz-utils jq nano

  if (( ! SKIP_STORAGE )) && [[ ! -d $HOME/storage ]]; then
    info "Requesting shared-storage access (Android may show a dialog)"
    run termux-setup-storage || warn "termux-setup-storage did not complete; run it later"
  fi

  run mkdir -p "$HOME/.shortcuts" "$(cache_dir)"
  ok "Termux packages ready"
}

adb_cmd() {
  if [[ -n $ADB_SERIAL ]]; then
    adb -s "$ADB_SERIAL" "$@"
  else
    adb "$@"
  fi
}

phase_android() {
  if (( SKIP_ANDROID )); then
    ok "Android adb phase skipped"
    return 0
  fi


  if ! have adb; then
    warn "adb is not installed in Termux; run these from a laptop or install android-tools:"
    cat <<'EOF'
  adb shell settings put global settings_enable_monitor_phantom_procs false
  adb shell pm grant com.termux.x11 android.permission.WRITE_SECURE_SETTINGS
EOF
    return 0
  fi

  local devices
  devices=$(adb devices 2>/dev/null | awk 'NR > 1 && $2 == "device" { print $1 }' || true)
  if [[ -z $devices ]]; then
    warn "no authorized adb device; pair wireless debugging or connect USB, then re-run --skip-android=0"
    return 0
  fi

  run adb_cmd shell settings put global settings_enable_monitor_phantom_procs false \
    || warn "could not set the phantom-process global setting"
  run adb_cmd shell pm grant com.termux.x11 android.permission.WRITE_SECURE_SETTINGS \
    || warn "could not grant WRITE_SECURE_SETTINGS to Termux:X11"
  ok "Android settings applied"
}

phase_distro() {

  if have proot-distro && container_exists; then
    if (( RECREATE )); then
      warn "removing existing container $NAME because --recreate was given"
      local backup
      backup="$(state_dir)/backups/$NAME-$(timestamp).tar.gz"
      run mkdir -p "$(dirname "$backup")"
      if ! run proot-distro backup --output "$backup" "$NAME"; then
        die "backup failed; refusing to remove $NAME"
      fi
      run proot-distro remove "$NAME"
    else
      ok "container $NAME already exists; reusing it (use --recreate to replace)"
      return 0
    fi
  fi

  if [[ $DISTRO == debian || $DISTRO == debian-testing ]]; then
    local image=debian:trixie
    [[ $DISTRO == debian-testing ]] && image=debian:testing
    if pd_is_modern || (( DRY_RUN )); then
      run proot-distro install --name "$NAME" "$image"
    else
      [[ $DISTRO == debian && $NAME == debian ]] ||
        die "proot-distro $BRAZO_PD_VERSION is too old for $DISTRO; use --name debian with --distro debian or upgrade proot-distro"
      run proot-distro install debian
    fi
  else
    local tarball cache
    cache=$(cache_dir)
    tarball="$cache/ArchLinuxARM-aarch64-latest.tar.gz"
    run mkdir -p "$cache"
    if [[ ! -f $tarball || ! -f $tarball.md5 ]]; then
      run curl -fL "http://os.archlinuxarm.org/os/ArchLinuxARM-aarch64-latest.tar.gz" -o "$tarball"
      run curl -fL "http://os.archlinuxarm.org/os/ArchLinuxARM-aarch64-latest.tar.gz.md5" -o "$tarball.md5"
    fi
    if (( ! DRY_RUN )); then
      local expected actual
      expected=$(awk '{ print $1; exit }' "$tarball.md5")
      actual=$(md5sum "$tarball" | awk '{ print $1 }')
      [[ -n $expected && $expected == "$actual" ]] || die "Arch Linux ARM tarball checksum failed"
    fi
    if pd_is_modern; then
      run proot-distro install --name "$NAME" "$tarball"
    else
      [[ $NAME == archlinux ]] || die "proot-distro $BRAZO_PD_VERSION cannot name an Arch container; use --name archlinux"
      run proot-distro install "$tarball"
    fi
  fi

  ok "guest installed"
}

stage_payload() {
  local cache tar
  cache=$(cache_dir)
  tar="$cache/payload.tar.gz"
  run mkdir -p "$cache"
  if (( ! DRY_RUN )); then
    tar -C "$ROOT_DIR/payload" -czf "$tar" guest themes
  else
    printf '%s[plan]%s tar -C %q -czf %q guest themes\n' "$C_DIM" "$C_RESET" "$ROOT_DIR/payload" "$tar"
  fi
  run proot-distro copy "$tar" "$NAME:/opt/brazo-payload.tar.gz"
  run proot-distro login "$NAME" --user root -- mkdir -p /opt/brazo-payload
  run proot-distro login "$NAME" --user root -- tar -xzf /opt/brazo-payload.tar.gz -C /opt/brazo-payload
  run proot-distro login "$NAME" --user root -- rm -f /opt/brazo-payload.tar.gz
}

phase_guest() {

  stage_payload

  local envs=(
    "BRAZO_USER=$USER_NAME"
    "BRAZO_DISTRO=$DISTRO"
    "BRAZO_PROFILE=$PROFILE"
    "BRAZO_RESOLUTION=$RESOLUTION"
    "BRAZO_DPI=$DPI"
    "BRAZO_GPU_MODE=$GPU_MODE"
    "BRAZO_THEME=$THEME"
    "BRAZO_WITH_TOOLCHAIN=$WITH_TOOLCHAIN"
  )

  run proot-distro login "$NAME" --user root --shared-tmp -- env "${envs[@]}" \
    /bin/bash /opt/brazo-payload/guest/setup.sh

  ok "guest base ready"
}

phase_toolchain() {
  if (( ! WITH_TOOLCHAIN )) || [[ $PROFILE == lean ]]; then
    ok "toolchain skipped"
    return 0
  fi

  run_guest_shell "$USER_NAME" \
    "BRAZO_PROFILE=$PROFILE /bin/bash /opt/brazo-payload/guest/toolchain.sh" \
    || warn "toolchain reported a problem; rerun /opt/brazo-payload/guest/toolchain.sh in the guest"

  ok "toolchain phase finished"
}

dotfiles_guest_state() {
  # Prints: missing | git | plain | unknown.
  if (( DRY_RUN )); then
    if [[ ${BRAZO_TEST_MODE:-0} != 1 ]] && container_exists; then
      local state
      state=$(proot-distro login "$NAME" --user "$USER_NAME" --shared-tmp -- \
        /bin/bash -lc 'if [ ! -e "$HOME/dotfiles" ]; then echo missing; elif [ -d "$HOME/dotfiles/.git" ]; then echo git; else echo plain; fi' \
        2>/dev/null) || state=unknown
      case $state in
        missing|git|plain) printf '%s\n' "$state" ;;
        *) printf 'unknown\n' ;;
      esac
      return 0
    fi
    printf 'unknown\n'
    return 0
  fi
  if ! run_guest_shell "$USER_NAME" 'test -e "$HOME/dotfiles"' >/dev/null 2>&1; then
    printf 'missing\n'
  elif run_guest_shell "$USER_NAME" 'test -d "$HOME/dotfiles/.git"' >/dev/null 2>&1; then
    printf 'git\n'
  else
    printf 'plain\n'
  fi
}

stage_local_dotfiles() {
  local cache bundle tar
  cache=$(cache_dir)
  bundle="$cache/dotfiles.bundle"
  tar="$cache/dotfiles.tar.gz"
  run mkdir -p "$cache"

  if [[ -d $DOTFILES_RESOLVED/.git ]]; then
    if (( ! DRY_RUN )); then
      if git -C "$DOTFILES_RESOLVED" bundle create "$bundle" --all >/dev/null 2>&1; then
        proot-distro copy "$bundle" "$NAME:/opt/brazo-dotfiles.bundle" || return 1
        run_guest_shell "$USER_NAME" \
          "git clone /opt/brazo-dotfiles.bundle ~/dotfiles && rm -f /opt/brazo-dotfiles.bundle" || return 1
        return 0
      fi
      warn "could not create a git bundle from $DOTFILES_RESOLVED; falling back to a plain copy"
    else
      printf '%s[plan]%s git -C %q bundle create %q --all\n' "$C_DIM" "$C_RESET" "$DOTFILES_RESOLVED" "$bundle"
      printf '%s[plan]%s git clone /opt/brazo-dotfiles.bundle ~/dotfiles\n' "$C_DIM" "$C_RESET"
      return 0
    fi
  fi

  if (( ! DRY_RUN )); then
    tar -C "$DOTFILES_RESOLVED" -czf "$tar" . || return 1
  else
    printf '%s[plan]%s tar -C %q -czf %q .\n' "$C_DIM" "$C_RESET" "$DOTFILES_RESOLVED" "$tar"
  fi
  run proot-distro copy "$tar" "$NAME:/opt/brazo-dotfiles.tar.gz" || return 1
  run_guest_shell "$USER_NAME" \
    "mkdir -p ~/dotfiles && tar -xzf /opt/brazo-dotfiles.tar.gz -C ~/dotfiles && rm -f /opt/brazo-dotfiles.tar.gz" || return 1
}

post_install_dotfiles() {
  if (( ! WITH_DOTFILES )); then
    DOTFILES_POST_STATUS=skipped
    return 0
  fi
  if (( DRY_RUN )); then
    DOTFILES_POST_STATUS=dry-run
  else
    DOTFILES_POST_STATUS=ok
  fi
  if [[ -z ${DOTFILES_RESOLVED:-} ]]; then
    resolve_dotfiles
  fi

  local state modules commit
  state=$(dotfiles_guest_state)
  case $state in
    git)
      ok "using existing git checkout at ~/dotfiles (not deleting it)"
      if (( DOTFILES_UPDATE )); then
        if run_guest_shell "$USER_NAME" \
          'git -C "$HOME/dotfiles" diff --quiet --ignore-submodules -- && git -C "$HOME/dotfiles" diff --cached --quiet --ignore-submodules -- && git -C "$HOME/dotfiles" pull --ff-only'; then
          ok "updated ~/dotfiles with git pull --ff-only"
        else
          warn "existing ~/dotfiles is dirty or could not be updated; using it as-is"
        fi
      fi
      ;;
    plain)
      warn "~/dotfiles exists but is not a git checkout; using it as-is (nothing is deleted)"
      ;;
    missing|unknown)
      if [[ $DOTFILES_IS_LOCAL == 1 ]]; then
        info "cloning the local dotfiles checkout into ~/dotfiles"
        if ! stage_local_dotfiles; then
          warn "could not stage the local dotfiles checkout; skipping"
          DOTFILES_POST_STATUS=failed
          return 0
        fi
      else
        if ! run_guest_shell "$USER_NAME" \
          "git clone --depth 1 --branch $(printf '%q' "$DOTFILES_BRANCH") $(printf '%q' "$DOTFILES_RESOLVED") ~/dotfiles"; then
          warn "could not clone dotfiles from $DOTFILES_RESOLVED; skipping"
          DOTFILES_POST_STATUS=failed
          return 0
        fi
      fi
      ;;
  esac

  modules="zsh bash-bridge prompt-omp terminal-kitty git"
  if (( WITH_TOOLCHAIN )); then
    modules="zsh bash-bridge prompt-omp mise terminal-kitty git"
  fi

  if ! run_guest_shell "$USER_NAME" \
    "cd ~/dotfiles && DOTFILES_SKIP_DEPS=1 DOTFILES_NO_SUDO=1 ./dotfiles --yes apply $modules"; then
    warn "dotfiles apply reported a problem; run it manually in the guest"
    DOTFILES_POST_STATUS=failed
  fi

  if (( ! DRY_RUN )); then
    commit=$(run_guest_shell "$USER_NAME" \
      'git -C "$HOME/dotfiles" rev-parse --short HEAD 2>/dev/null || true' 2>/dev/null || true)
    if [[ -n $commit ]]; then
      ok "dotfiles checkout: $commit"
    fi
  fi

  if [[ $DOTFILES_POST_STATUS == failed ]]; then
    warn "optional dotfiles step finished with problems"
  else
    ok "optional dotfiles step finished"
  fi
}

phase_launcher() {
  local config
  config=$(cat <<EOF
# brazo configuration (generated)
BRAZO_DISTRO=$NAME
BRAZO_DISTRO_ID=$DISTRO
BRAZO_DISTRO_FAMILY=$(distro_family)
BRAZO_USER=$USER_NAME
BRAZO_RESOLUTION=$RESOLUTION
BRAZO_DPI=$DPI
BRAZO_GPU_MODE=$GPU_MODE
BRAZO_THEME=$THEME
EOF
)
  printf '%s\n' "$config" | write_file_if_changed "$HOME/.config/brazo/config"

  run mkdir -p "$HOME/.shortcuts"
  run install -m 0755 "$ROOT_DIR/payload/termux/brazo" "$HOME/.shortcuts/Brazo"
  run install -m 0755 "$ROOT_DIR/payload/termux/brazo-safe" "$HOME/.shortcuts/Brazo-SAFE"
  run install -m 0755 "$ROOT_DIR/payload/termux/brazo-stop" "$HOME/.shortcuts/Brazo-Stop"
  run install -m 0755 "$ROOT_DIR/payload/termux/brazo-packages" "$HOME/.shortcuts/Brazo-Packages"
  run install -m 0755 "$ROOT_DIR/payload/termux/brazo-settings" "$HOME/.shortcuts/Brazo-Settings"
  run mkdir -p "$HOME/.local/bin"
  run install -m 0755 "$ROOT_DIR/payload/termux/brazo-packages" "$HOME/.local/bin/brazo-packages"
  run install -m 0755 "$ROOT_DIR/payload/termux/brazo-settings" "$HOME/.local/bin/brazo-settings"
  if [[ -n ${PREFIX:-} && -d $PREFIX/bin ]]; then
    run install -m 0755 "$ROOT_DIR/payload/termux/brazo-packages" "$PREFIX/bin/brazo-packages"
    run install -m 0755 "$ROOT_DIR/payload/termux/brazo-settings" "$PREFIX/bin/brazo-settings"
  fi

  if have termux-x11-preference; then
    local prefs=(
      "displayResolutionMode:exact"
      "displayResolutionExact:$RESOLUTION"
      "displayScale:100"
      "fullscreen:true"
      "forceOrientation:landscape"
      "screenIdleTimeout:never"
      "touchMode:2"
      "pointerCapture:false"
      "clipboardEnable:true"
      "showAdditionalKbd:false"
      "filterOutWinkey:true"
      "dexMetaKeyCapture:true"
      "adjustHeightForEK:false"
      "ekbarPosition:bottom"
      "preferScancodes:true"
      "enableAccessibilityServiceAutomatically:true"
    )
    local pref
    for pref in "${prefs[@]}"; do
      run termux-x11-preference "$pref" || warn "Termux:X11 preference not applied: $pref"
    done
  else
    warn "termux-x11-preference is missing; install termux-x11-nightly"
  fi

  ok "launcher ready; add the Termux:Widget to the home screen"
}

phase_verify() {
  if (( DRY_RUN )); then
    ok "dry run complete; nothing was changed"
    return 0
  fi

  local failures=0
  local cmd
  for cmd in termux-x11 proot-distro pulseaudio; do
    if have "$cmd"; then ok "Termux: $cmd"; else warn "Termux: $cmd missing"; failures=$((failures + 1)); fi
  done

  if container_exists; then
    ok "container: $NAME"
  else
    warn "container $NAME not found"
    failures=$((failures + 1))
  fi

  if run_guest_shell "$USER_NAME" 'command -v awesome >/dev/null && awesome -c ~/.config/awesome/rc.lua -k' >/dev/null 2>&1; then
    ok "Awesome config validates"
  else
    warn "Awesome config did not validate; check ~/.config/awesome/rc.lua"
    failures=$((failures + 1))
  fi

  if run_guest_shell "$USER_NAME" 'command -v brazo-theme >/dev/null && brazo-theme --list' >/dev/null 2>&1; then
    ok "brazo-theme is available"
  else
    warn "brazo-theme is missing"
    failures=$((failures + 1))
  fi

  if run_guest_shell "$USER_NAME" 'test -x /usr/local/bin/brazo-packages && test -x /usr/local/bin/brazo-settings'; then
    ok "optional app and settings menus are available"
  else
    warn "brazo-packages or brazo-settings is missing"
    failures=$((failures + 1))
  fi

  if (( failures )); then
    warn "$failures verification item(s) need attention"
  else
    ok "verification passed"
  fi
}
