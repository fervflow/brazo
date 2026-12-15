#!/usr/bin/env bash
# shellcheck shell=bash
#
# Interactive installer wizard. It fills the same variables as the flags, then
# hands control back to install.sh.

WIZ_NEXT=0
WIZ_BACK=10
WIZ_QUIT=20

WIZ_CONTAINERS=""
WIZ_ADB_DEVICES=()
WIZ_WARNINGS=()
WIZ_RETURN_TO_REVIEW=0
WIZ_NAME_TOUCHED=0

wizard_themes() {
  local dir
  for dir in "$ROOT_DIR"/payload/themes/*/; do
    [[ -f $dir/colors.toml ]] && basename -- "$dir"
  done | sort
}

wizard_container_exists() {
  [[ -n $WIZ_CONTAINERS ]] && grep -qx -- "$NAME" <<< "$WIZ_CONTAINERS"
}

wizard_adb_label() {
  if ! have adb; then
    printf 'adb not installed'
  elif (( ${#WIZ_ADB_DEVICES[@]} == 0 )); then
    printf 'no authorized device'
  elif (( ${#WIZ_ADB_DEVICES[@]} == 1 )); then
    printf '%s' "${WIZ_ADB_DEVICES[0]}"
  else
    printf '%d devices' "${#WIZ_ADB_DEVICES[@]}"
  fi
}

wizard_profile_label() {
  case $PROFILE in
    lean) printf 'lean — desktop + shell + git only' ;;
    *) printf 'toolchain — mise + Node/Python/pnpm + Playwright + opencode' ;;
  esac
}

wizard_distro_label() {
  case $DISTRO in
    arch) printf 'Arch Linux ARM' ;;
    debian) printf 'Debian 13 (trixie, stable)' ;;
    *) printf 'Debian testing (forky)' ;;
  esac
}

wizard_dotfiles_source_label() {
  if (( ! WITH_DOTFILES )); then
    printf 'disabled'
    return 0
  fi

  resolve_dotfiles
  if [[ $DOTFILES_SOURCE == auto ]]; then
    if [[ $DOTFILES_IS_LOCAL == 1 ]]; then
      printf 'auto → local %s' "$DOTFILES_RESOLVED"
    else
      printf 'auto → GitHub %s' "$DOTFILES_RESOLVED"
    fi
  elif [[ $DOTFILES_IS_LOCAL == 1 ]]; then
    printf 'local %s' "$DOTFILES_RESOLVED"
  else
    printf '%s' "$DOTFILES_RESOLVED"
  fi
}

wizard_refresh_warnings() {
  PREFLIGHT_QUIET=1
  preflight_soft
  WIZ_WARNINGS=()
  if (( ${#PREFLIGHT_WARNINGS[@]} )); then
    WIZ_WARNINGS=("${PREFLIGHT_WARNINGS[@]}")
  fi
  if (( ${#WIZ_ADB_DEVICES[@]} == 0 && ! SKIP_ANDROID )); then
    WIZ_WARNINGS+=("no authorized adb device; Android settings are disabled")
  fi
}

wizard_prepare() {
  TUI_RAN=1
  WIZ_NAME_TOUCHED=$NAME_EXPLICIT
  if [[ -n $NAME && $NAME != "brazo-$DISTRO" ]]; then
    WIZ_NAME_TOUCHED=1
  fi
  WIZ_CONTAINERS=$(proot-distro list -q 2>/dev/null || true)

  WIZ_ADB_DEVICES=()
  if have adb; then
    mapfile -t WIZ_ADB_DEVICES < <(
      adb devices 2>/dev/null | awk 'NR > 1 && $2 == "device" { print $1 }'
    )
  fi
  if [[ -z $ADB_SERIAL && ${#WIZ_ADB_DEVICES[@]} -eq 1 ]]; then
    ADB_SERIAL=${WIZ_ADB_DEVICES[0]}
  fi
  if (( ${#WIZ_ADB_DEVICES[@]} == 0 )); then
    SKIP_ANDROID=1
  fi

  wizard_refresh_warnings
}

wizard_edit_user() {
  local value
  while :; do
    value=$(tui_input "Guest Linux user (not your Android user)" "$USER_NAME" "brazo") || return 1
    if [[ $value == root ]]; then
      tui_status error "Do not use root as the guest desktop user."
    elif [[ $value =~ ^[a-z_][a-z0-9_-]*$ ]]; then
      USER_NAME=$value
      USER_EXPLICIT=1
      return 0
    else
      tui_status error "Invalid Linux user name: $value"
    fi
    tui_pause
  done
}

wizard_edit_container() {
  local value
  while :; do
    value=$(tui_input "Container name" "$NAME" "brazo-$DISTRO") || return 1
    if [[ $value =~ ^[A-Za-z0-9][A-Za-z0-9._-]*$ ]]; then
      NAME=$value
      NAME_EXPLICIT=1
      WIZ_NAME_TOUCHED=1
      return 0
    fi
    tui_status error "Invalid container name: $value"
    tui_pause
  done
}

wizard_environment_screen() {
  tui_header "Environment" "step 1 of 6 · device check"

  if [[ ${BRAZO_TEST_MODE:-0} == 1 ]]; then
    tui_status warn "test mode: hardware checks are bypassed"
  fi

  tui_kv "Termux" "$([[ $BRAZO_IS_TERMUX == 1 ]] && printf 'yes' || printf 'no')"
  tui_kv "Architecture" "$BRAZO_ARCH"
  tui_kv "Android API" "$BRAZO_ANDROID_API"
  tui_kv "Page size" "$BRAZO_PAGE_SIZE"
  tui_kv "Free space" "$BRAZO_FREE_GB GiB"
  tui_kv "Termux:X11" "$([[ $BRAZO_HAS_X11_APP == 1 ]] && printf 'installed' || printf 'missing')"
  tui_kv "Termux:Widget" "$([[ $BRAZO_HAS_WIDGET_APP == 1 ]] && printf 'installed' || printf 'missing')"
  tui_kv "KGSL" "$([[ $BRAZO_HAS_KGSL == 1 ]] && printf '/dev/kgsl-3d0' || printf 'unavailable')"
  tui_kv "proot-distro" "$BRAZO_PD_VERSION"
  tui_kv "adb" "$(wizard_adb_label)"

  if (( ${#WIZ_WARNINGS[@]} )); then
    tui_section "Warnings"
    local warning
    for warning in "${WIZ_WARNINGS[@]}"; do
      tui_status warn "$warning"
    done
  fi

  tui_footer
  local choice
  choice=$(tui_menu "Continue?" "Continue" "Quit") || return $WIZ_QUIT
  case $choice in
    Continue) return $WIZ_NEXT ;;
    *) return $WIZ_QUIT ;;
  esac
}

wizard_system_screen() {
  local choice value
  while :; do
    tui_header "System" "step 2 of 6 · installation target"
    tui_kv "Distribution" "$(wizard_distro_label)"
    tui_kv "Profile" "$(wizard_profile_label)"
    tui_kv "Guest user" "$USER_NAME"
    if wizard_container_exists; then
      tui_kv "Container" "$NAME (existing; will reuse)"
    else
      tui_kv "Container" "$NAME"
    fi
    tui_footer
    choice=$(tui_menu "Select a field" \
      "Distribution" "Profile" "Guest user" "Container" "Continue" "Back") || return $WIZ_BACK

    case $choice in
      Distribution)
        value=$(tui_menu "Distribution" \
          "Debian testing (recommended)" \
          "Debian 13 (stable)" \
          "Arch Linux ARM") || continue
        case $value in
          "Debian testing"*) DISTRO=debian-testing ;;
          "Debian 13"*) DISTRO=debian ;;
          Arch*) DISTRO=arch ;;
        esac
        if (( ! WIZ_NAME_TOUCHED )); then
          NAME="brazo-$DISTRO"
        fi
        ;;
      Profile)
        value=$(tui_menu "Profile" \
          "toolchain — mise, Node/Python/pnpm, Playwright, opencode" \
          "lean — desktop, shell and git only") || continue
        case $value in
          toolchain*) PROFILE=toolchain; PROFILE_EXPLICIT=1; NO_TOOLCHAIN=0 ;;
          lean*) PROFILE=lean; PROFILE_EXPLICIT=1; NO_TOOLCHAIN=0 ;;
        esac
        normalize_profile
        ;;
      "Guest user")
        wizard_edit_user || continue
        ;;
      Container)
        wizard_edit_container || continue
        ;;
      Continue)
        return $WIZ_NEXT
        ;;
      Back)
        return $WIZ_BACK
        ;;
    esac
  done
}

wizard_edit_resolution() {
  local value
  value=$(tui_menu "Resolution" \
    "1920x1200 (default)" \
    "1600x1024 (recommended for 12-inch)" \
    "1920x1080" \
    "2560x1600" \
    "Custom…") || return 1
  case $value in
    Custom*) value=$(tui_input "Resolution (WxH)" "$RESOLUTION" "1920x1200") || return 1 ;;
    *) value=${value%% *} ;;
  esac
  if [[ $value =~ ^[0-9]{3,5}x[0-9]{3,5}$ ]]; then
    RESOLUTION=$value
    RESOLUTION_EXPLICIT=1
    return 0
  fi
  tui_status error "Resolution must look like 1920x1200."
  tui_pause
  return 1
}

wizard_edit_dpi() {
  local value
  value=$(tui_menu "DPI" "120 (default)" "100" "140" "160" "Custom…") || return 1
  case $value in
    Custom*) value=$(tui_input "DPI" "$DPI" "120") || return 1 ;;
    *) value=${value%% *} ;;
  esac
  if [[ $value =~ ^[0-9]{2,3}$ ]]; then
    DPI=$value
    DPI_EXPLICIT=1
    return 0
  fi
  tui_status error "DPI must be a number."
  tui_pause
  return 1
}

wizard_edit_theme() {
  local -a themes=()
  local theme
  mapfile -t themes < <(wizard_themes)
  if (( ${#themes[@]} == 0 )); then
    tui_status error "No bundled themes found."
    tui_pause
    return 1
  fi
  theme=$(tui_menu "Theme" "${themes[@]}") || return 1
  THEME=$theme
  THEME_EXPLICIT=1
}

wizard_display_screen() {
  local choice value
  while :; do
    tui_header "Display & appearance" "step 3 of 6"
    tui_kv "GPU policy" "$GPU_MODE"
    tui_kv "Resolution" "$RESOLUTION"
    tui_kv "DPI" "$DPI"
    tui_kv "Theme" "$THEME"
    if (( ! BRAZO_HAS_KGSL )); then
      tui_note "KGSL is unavailable; auto and llvmpipe will use software rendering."
    fi
    tui_footer
    choice=$(tui_menu "Select a field" \
      "GPU policy" "Resolution" "DPI" "Theme" "Continue" "Back") || return $WIZ_BACK

    case $choice in
      "GPU policy")
        value=$(tui_menu "GPU policy" \
          "auto — detect KGSL, fall back to llvmpipe" \
          "kgsl — force Adreno KGSL" \
          "llvmpipe — software rendering") || continue
        case $value in
          auto*) GPU_MODE=auto ;;
          kgsl*) GPU_MODE=kgsl ;;
          llvmpipe*) GPU_MODE=llvmpipe ;;
        esac
        GPU_EXPLICIT=1
        ;;
      Resolution) wizard_edit_resolution || continue ;;
      DPI) wizard_edit_dpi || continue ;;
      Theme) wizard_edit_theme || continue ;;
      Continue) return $WIZ_NEXT ;;
      Back) return $WIZ_BACK ;;
    esac
  done
}

wizard_edit_dotfiles_source() {
  local choice value
  choice=$(tui_menu "Dotfiles source" \
    "auto — local checkout if found, else GitHub" \
    "GitHub — fervflow/dotfiles" \
    "Local path or URL") || return 1

  case $choice in
    auto*)
      DOTFILES_SOURCE=auto
      ;;
    GitHub*)
      DOTFILES_SOURCE=https://github.com/fervflow/dotfiles.git
      ;;
    "Local path or URL")
      value=$(tui_input "Dotfiles path or URL" "$DOTFILES_SOURCE" "/path/to/dotfiles") || return 1
      if [[ $value == *://* || $value == git@* ]]; then
        DOTFILES_SOURCE=$value
      elif [[ -d $value ]]; then
        DOTFILES_SOURCE=$value
      else
        tui_status error "Not a directory: $value"
        tui_pause
        return 1
      fi
      ;;
  esac
  DOTFILES_SOURCE_EXPLICIT=1
  resolve_dotfiles
}

wizard_edit_dotfiles_branch() {
  local value
  value=$(tui_input "Dotfiles branch or tag" "$DOTFILES_BRANCH" "master") || return 1
  [[ -n $value ]] || return 1
  DOTFILES_BRANCH=$value
  DOTFILES_BRANCH_EXPLICIT=1
}

wizard_dotfiles_screen() {
  local choice
  while :; do
    tui_header "Dotfiles" "step 4 of 6 · optional post-install"
    if (( WITH_DOTFILES )); then
      resolve_dotfiles
      tui_kv "Run after install" "yes"
      tui_kv "Source" "$(wizard_dotfiles_source_label)"
      if [[ ${DOTFILES_IS_LOCAL:-0} != 1 ]]; then
        tui_kv "Branch" "$DOTFILES_BRANCH"
      fi
      tui_kv "Update checkout" "$([[ $DOTFILES_UPDATE == 1 ]] && printf yes || printf no)"
    else
      tui_kv "Run after install" "no"
      tui_note "Optional user layer. It runs only after brazo is installed and verified."
    fi
    tui_note "Target: ~/dotfiles. Existing checkouts are reused and never deleted."
    tui_footer
    choice=$(tui_menu "Select a field" \
      "Run dotfiles after install: $([[ $WITH_DOTFILES == 1 ]] && printf yes || printf no)" \
      "Source" "Branch" "Update checkout: $([[ $DOTFILES_UPDATE == 1 ]] && printf yes || printf no)" \
      "Continue" "Back") || return $WIZ_BACK

    case $choice in
      "Run dotfiles after install:"*)
        WITH_DOTFILES=$((1 - WITH_DOTFILES))
        WITH_DOTFILES_EXPLICIT=1
        ;;
      Source) wizard_edit_dotfiles_source || continue ;;
      Branch)
        if (( ! WITH_DOTFILES )); then
          tui_status warn "Dotfiles will not run after installation."
          tui_pause
        elif [[ $DOTFILES_IS_LOCAL == 1 ]]; then
          tui_status warn "The branch only applies to a remote clone."
          tui_pause
        else
          wizard_edit_dotfiles_branch || continue
        fi
        ;;
      "Update checkout:"*)
        DOTFILES_UPDATE=$((1 - DOTFILES_UPDATE))
        ;;
      Continue) return $WIZ_NEXT ;;
      Back) return $WIZ_BACK ;;
    esac
  done
}

wizard_edit_adb_serial() {
  local -a options=("auto (first authorized device)")
  local device choice
  for device in "${WIZ_ADB_DEVICES[@]}"; do
    options+=("$device")
  done
  choice=$(tui_menu "ADB device" "${options[@]}") || return 1
  if [[ $choice == auto* ]]; then
    ADB_SERIAL=""
  else
    ADB_SERIAL=$choice
  fi
}

wizard_options_screen() {
  local choice
  while :; do
    tui_header "Options" "step 5 of 6"
    if (( SKIP_TERMUX )); then
      tui_kv "Shared storage" "n/a (Termux phase skipped)"
    else
      tui_kv "Shared storage" "$([[ $SKIP_STORAGE == 1 ]] && printf 'no' || printf 'yes')"
    fi
    tui_kv "Android via adb" "$([[ $SKIP_ANDROID == 1 ]] && printf 'no' || printf 'yes') ($(wizard_adb_label))"
    tui_kv "Recreate container" "$([[ $RECREATE == 1 ]] && printf 'yes' || printf 'no')$(wizard_container_exists && printf ' (existing)' || printf ' (none)')"
    tui_kv "Force conflicts" "$([[ $FORCE == 1 ]] && printf 'yes' || printf 'no')"
    tui_kv "Dry run" "$([[ $DRY_RUN == 1 ]] && printf 'yes' || printf 'no')"
    tui_kv "Verbose commands" "$([[ $VERBOSE == 1 ]] && printf 'yes' || printf 'no')"
    if (( ${#WIZ_ADB_DEVICES[@]} > 1 )); then
      tui_kv "ADB serial" "${ADB_SERIAL:-auto}"
    fi
    tui_footer
    choice=$(tui_menu "Toggle an option" \
      "Shared storage: $([[ $SKIP_TERMUX == 1 ]] && printf 'n/a' || { [[ $SKIP_STORAGE == 1 ]] && printf no || printf yes; })" \
      "Android settings via adb: $([[ $SKIP_ANDROID == 1 ]] && printf no || printf yes)" \
      "Recreate existing container: $([[ $RECREATE == 1 ]] && printf yes || printf no)" \
      "Force conflicting files: $([[ $FORCE == 1 ]] && printf yes || printf no)" \
      "Dry run: $([[ $DRY_RUN == 1 ]] && printf yes || printf no)" \
      "Verbose commands: $([[ $VERBOSE == 1 ]] && printf yes || printf no)" \
      "Skip Termux package phase: $([[ $SKIP_TERMUX == 1 ]] && printf yes || printf no)" \
      "ADB serial" \
      "Continue" "Back") || return $WIZ_BACK

    case $choice in
      "Shared storage:"*)
        if (( SKIP_TERMUX )); then
          tui_status warn "The Termux package phase is skipped; storage setup will not run."
          tui_pause
        else
          SKIP_STORAGE=$((1 - SKIP_STORAGE))
        fi
        ;;
      "Android settings via adb:"*)
        SKIP_ANDROID=$((1 - SKIP_ANDROID))
        ;;
      "Recreate existing container:"*)
        if ! wizard_container_exists; then
          tui_status warn "No existing container named $NAME."
          tui_pause
        elif (( RECREATE )); then
          RECREATE=0
        elif tui_confirm "Back up and remove $NAME before reinstalling?" no; then
          RECREATE=1
        fi
        ;;
      "Force conflicting files:"*)
        if (( FORCE )); then
          FORCE=0
        elif tui_confirm "Back up and replace conflicting files?" no; then
          FORCE=1
        fi
        ;;
      "Dry run:"*) DRY_RUN=$((1 - DRY_RUN)) ;;
      "Verbose commands:"*) VERBOSE=$((1 - VERBOSE)) ;;
      "Skip Termux package phase:"*)
        SKIP_TERMUX=$((1 - SKIP_TERMUX))
        if (( SKIP_TERMUX )); then
          tui_status warn "Termux packages will not be installed or updated."
          tui_pause
        fi
        ;;
      "ADB serial")
        if (( ${#WIZ_ADB_DEVICES[@]} > 1 )); then
          wizard_edit_adb_serial || continue
        else
          tui_status warn "Only one authorized device; the serial is selected automatically."
          tui_pause
        fi
        ;;
      Continue) return $WIZ_NEXT ;;
      Back) return $WIZ_BACK ;;
    esac
  done
}

wizard_review_screen() {
  local choice
  wizard_refresh_warnings

  while :; do
    tui_header "Review" "step 6 of 6 · nothing has been changed yet"
    tui_kv "System" "$(wizard_distro_label) · $PROFILE · $USER_NAME · $NAME"
    tui_kv "Display" "$GPU_MODE · $RESOLUTION · ${DPI} DPI · $THEME"
    if (( WITH_DOTFILES )); then
      tui_kv "Post-install" "dotfiles → $(wizard_dotfiles_source_label)"
    else
      tui_kv "Post-install" "dotfiles off (run later with --dotfiles-only)"
    fi
    tui_kv "Options" \
      "storage $([[ $SKIP_TERMUX == 1 ]] && printf 'n/a' || { [[ $SKIP_STORAGE == 1 ]] && printf no || printf yes; }) · adb $([[ $SKIP_ANDROID == 1 ]] && printf no || printf yes) · recreate $([[ $RECREATE == 1 ]] && printf yes || printf no) · force $([[ $FORCE == 1 ]] && printf yes || printf no)"

    if (( ${#WIZ_WARNINGS[@]} )); then
      tui_section "Warnings"
      local warning
      for warning in "${WIZ_WARNINGS[@]}"; do
        tui_status warn "$warning"
      done
    fi

    tui_footer
    local install_label="Install now"
    (( DRY_RUN )) && install_label="Show dry-run plan"
    choice=$(tui_menu "Review" \
      "$install_label" \
      "Dry run: $([[ $DRY_RUN == 1 ]] && printf yes || printf no)" \
      "Edit System" "Edit Display" "Edit Dotfiles" "Edit Options" "Quit") || return $WIZ_QUIT

    case $choice in
      "Install now"|"Show dry-run plan")
        if (( DRY_RUN )); then
          return $WIZ_NEXT
        fi
        if (( RECREATE )); then
          tui_confirm "Back up and remove $NAME before reinstalling?" no || continue
        fi
        tui_confirm "Install brazo with these settings?" yes || continue
        return $WIZ_NEXT
        ;;
      "Dry run:"*)
        DRY_RUN=$((1 - DRY_RUN))
        ;;
      "Edit System") return 2 ;;
      "Edit Display") return 3 ;;
      "Edit Dotfiles") return 4 ;;
      "Edit Options") return 5 ;;
      "Quit") return $WIZ_QUIT ;;
    esac
  done
}

wizard_save_answers() {
  local dir file
  dir=$(state_dir)
  file="$dir/answers.env"
  mkdir -p "$dir"
  {
    printf '# Generated by the brazo installer; safe to delete.\n'
    printf 'BRAZO_DISTRO=%s\n' "$DISTRO"
    printf 'BRAZO_NAME=%s\n' "$NAME"
    printf 'BRAZO_USER=%s\n' "$USER_NAME"
    printf 'BRAZO_PROFILE=%s\n' "$PROFILE"
    printf 'BRAZO_GPU_MODE=%s\n' "$GPU_MODE"
    printf 'BRAZO_RESOLUTION=%s\n' "$RESOLUTION"
    printf 'BRAZO_DPI=%s\n' "$DPI"
    printf 'BRAZO_THEME=%s\n' "$THEME"
    printf 'BRAZO_DOTFILES_SOURCE=%s\n' "$DOTFILES_SOURCE"
    printf 'BRAZO_DOTFILES_BRANCH=%s\n' "$DOTFILES_BRANCH"
  } > "$file"
}

wizard_quit() {
  if tui_confirm "Quit without installing?" yes; then
    return 0
  fi
  return 1
}

wizard_main() {
  wizard_prepare

  local step=1 rc
  while :; do
    case $step in
      1) wizard_environment_screen; rc=$? ;;
      2) wizard_system_screen; rc=$? ;;
      3) wizard_display_screen; rc=$? ;;
      4) wizard_dotfiles_screen; rc=$? ;;
      5) wizard_options_screen; rc=$? ;;
      6) wizard_review_screen; rc=$? ;;
      *) rc=$WIZ_QUIT ;;
    esac

    case $step in
      6)
        case $rc in
          0) wizard_save_answers; return 0 ;;
          2|3|4|5) step=$rc; WIZ_RETURN_TO_REVIEW=1 ;;
          $WIZ_QUIT) wizard_quit || continue; return 1 ;;
          *) : ;;
        esac
        ;;
      *)
        case $rc in
          $WIZ_NEXT)
            if (( WIZ_RETURN_TO_REVIEW )); then
              step=6
              WIZ_RETURN_TO_REVIEW=0
            else
              step=$((step + 1))
            fi
            ;;
          $WIZ_BACK)
            if (( WIZ_RETURN_TO_REVIEW )); then
              step=6
              WIZ_RETURN_TO_REVIEW=0
            elif (( step > 1 )); then
              step=$((step - 1))
            else
              wizard_quit || continue
              return 1
            fi
            ;;
          $WIZ_QUIT)
            wizard_quit || continue
            return 1
            ;;
          *) : ;;
        esac
        ;;
    esac
  done
}
