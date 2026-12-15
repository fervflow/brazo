#!/usr/bin/env bash
# shellcheck shell=bash
#
# Command-line parsing and resolved configuration.

DISTRO=${DISTRO:-debian-testing}
NAME=${NAME:-}
USER_NAME=${USER_NAME:-}
PROFILE=${PROFILE:-toolchain}
DISTRO_EXPLICIT=${DISTRO_EXPLICIT:-0}
NAME_EXPLICIT=${NAME_EXPLICIT:-0}
USER_EXPLICIT=${USER_EXPLICIT:-0}
PROFILE_EXPLICIT=${PROFILE_EXPLICIT:-0}
GPU_EXPLICIT=${GPU_EXPLICIT:-0}
RESOLUTION_EXPLICIT=${RESOLUTION_EXPLICIT:-0}
DPI_EXPLICIT=${DPI_EXPLICIT:-0}
THEME_EXPLICIT=${THEME_EXPLICIT:-0}
DOTFILES_SOURCE_EXPLICIT=${DOTFILES_SOURCE_EXPLICIT:-0}
DOTFILES_BRANCH_EXPLICIT=${DOTFILES_BRANCH_EXPLICIT:-0}
WITH_DOTFILES_EXPLICIT=${WITH_DOTFILES_EXPLICIT:-0}
NO_TOOLCHAIN=${NO_TOOLCHAIN:-0}
GPU_MODE=${GPU_MODE:-auto}
RESOLUTION=${RESOLUTION:-1920x1200}
DPI=${DPI:-120}
THEME=${THEME:-catppuccin}
DOTFILES_SOURCE=${DOTFILES_SOURCE:-auto}
DOTFILES_BRANCH=${DOTFILES_BRANCH:-master}
DOTFILES_UPDATE=${DOTFILES_UPDATE:-0}
WITH_DOTFILES=${WITH_DOTFILES:-0}
DOTFILES_ONLY=${DOTFILES_ONLY:-0}
WITH_TOOLCHAIN=${WITH_TOOLCHAIN:-1}
SKIP_STORAGE=${SKIP_STORAGE:-0}
ADB_SERIAL=${ADB_SERIAL:-}
TUI_MODE=${TUI_MODE:-auto}
TUI_BACKEND=${TUI_BACKEND:-auto}
TUI_RAN=${TUI_RAN:-0}

usage() {
  cat <<'EOF'
Usage: ./install.sh [options]

Install a lean Linux desktop in Termux + proot + Termux:X11.

With no options in a terminal, the interactive wizard opens. Flags seed the
wizard, and `--yes` or `--no-tui` keeps the old fully scriptable path.

Options:
  --distro debian-testing|debian|arch
                            Guest distribution: Debian testing (default),
                            Debian 13 stable, or Arch Linux ARM
  --name NAME               Container name (default: brazo-debian-testing /
                            brazo-debian / brazo-arch)
  --user NAME               Linux user inside the guest (default: guessed)
  --profile lean|toolchain  Package/tool profile (default: toolchain)
  --gpu auto|kgsl|llvmpipe  Initial GPU policy (default: auto)
  --resolution WxH          Termux:X11 X root (default: 1920x1200)
  --dpi N                   X11 DPI (default: 120)
  --theme NAME              Initial palette (default: catppuccin)
  --dotfiles PATH|URL|auto  Source for the optional post-install step (needs --with-dotfiles)
  --dotfiles-branch NAME    Branch or tag for a remote clone
  --dotfiles-update         Update an existing clean checkout with git pull --ff-only
  --with-dotfiles           Run the optional dotfiles step after brazo is installed
  --dotfiles-only           Only run the optional dotfiles step (brazo must exist)
  --no-dotfiles             Explicitly disable the dotfiles step (default)
  --no-toolchain            Skip mise toolchains, Playwright and opencode
  --skip-storage            Do not run termux-setup-storage
  --skip-termux             Assume Termux packages are already installed
  --skip-android            Do not try adb-based Android settings
  --adb-serial SERIAL       Pick one adb device
  --recreate                Back up and remove an existing brazo container
  --tui                     Force the interactive wizard
  --no-tui                  Disable the wizard (for scripts and tests)
  --tui-backend gum|plain   Prompt backend (default: auto)
  -n, --dry-run             Print actions, change nothing
  -y, --yes                 Answer yes to prompts and skip the wizard
      --force               Back up and replace conflicting files
      --verbose             Print commands
      --no-color            Disable colors
  -h, --help                Show this help
      --version             Show version

Profiles:
  lean       X11 + Awesome + terminal + shell + git.
  toolchain  lean + mise (Node/Python/pnpm) + Playwright Chromium + opencode.

`dev` and `--no-dev` remain accepted as deprecated aliases for `toolchain` and
`--no-toolchain`.

Editor, browser, media, document and image apps are not profile defaults. After
the first boot, brazo-packages installs or removes them and brazo-settings
switches the theme and wallpaper.

Examples:
  ./install.sh
  ./install.sh --distro debian --profile lean
  ./install.sh --distro arch --profile lean
  ./install.sh --dry-run --no-tui --user yourname
  ./install.sh --with-dotfiles --dotfiles /home/fer/Projects/dotfiles
  ./install.sh --dotfiles-only
EOF
}

parse_args() {
  while (( $# > 0 )); do
    case $1 in
      --distro) shift; DISTRO=${1:-}; DISTRO_EXPLICIT=1; [[ -n $DISTRO ]] || die "--distro needs a value" ;;
      --name) shift; NAME=${1:-}; NAME_EXPLICIT=1; [[ -n $NAME ]] || die "--name needs a value" ;;
      --user) shift; USER_NAME=${1:-}; USER_EXPLICIT=1; [[ -n $USER_NAME ]] || die "--user needs a value" ;;
      --profile) shift; PROFILE=${1:-}; PROFILE_EXPLICIT=1; [[ -n $PROFILE ]] || die "--profile needs a value" ;;
      --gpu) shift; GPU_MODE=${1:-}; GPU_EXPLICIT=1; [[ -n $GPU_MODE ]] || die "--gpu needs a value" ;;
      --resolution) shift; RESOLUTION=${1:-}; RESOLUTION_EXPLICIT=1; [[ -n $RESOLUTION ]] || die "--resolution needs a value" ;;
      --dpi) shift; DPI=${1:-}; DPI_EXPLICIT=1; [[ -n $DPI ]] || die "--dpi needs a value" ;;
      --theme) shift; THEME=${1:-}; THEME_EXPLICIT=1; [[ -n $THEME ]] || die "--theme needs a value" ;;
      --dotfiles) shift; DOTFILES_SOURCE=${1:-}; DOTFILES_SOURCE_EXPLICIT=1; [[ -n $DOTFILES_SOURCE ]] || die "--dotfiles needs a value" ;;
      --dotfiles-branch) shift; DOTFILES_BRANCH=${1:-}; DOTFILES_BRANCH_EXPLICIT=1; [[ -n $DOTFILES_BRANCH ]] || die "--dotfiles-branch needs a value" ;;
      --dotfiles-update) DOTFILES_UPDATE=1 ;;
      --no-dotfiles-update) DOTFILES_UPDATE=0 ;;
      --with-dotfiles) WITH_DOTFILES=1; WITH_DOTFILES_EXPLICIT=1 ;;
      --dotfiles-only) DOTFILES_ONLY=1; WITH_DOTFILES=1; WITH_DOTFILES_EXPLICIT=1 ;;
      --no-dotfiles) WITH_DOTFILES=0; WITH_DOTFILES_EXPLICIT=1 ;;
      --no-toolchain|--no-dev) NO_TOOLCHAIN=1 ;;
      --skip-storage) SKIP_STORAGE=1 ;;
      --skip-termux) SKIP_TERMUX=1 ;;
      --skip-android) SKIP_ANDROID=1 ;;
      --adb-serial) shift; ADB_SERIAL=${1:-}; [[ -n $ADB_SERIAL ]] || die "--adb-serial needs a value" ;;
      --recreate) RECREATE=1 ;;
      --tui) TUI_MODE=on ;;
      --no-tui) TUI_MODE=off ;;
      --tui-backend) shift; TUI_BACKEND=${1:-}; [[ -n $TUI_BACKEND ]] || die "--tui-backend needs a value" ;;
      -n|--dry-run) DRY_RUN=1 ;;
      -y|--yes) YES=1 ;;
      --force) FORCE=1 ;;
      --verbose) VERBOSE=1 ;;
      --no-color) NO_COLOR=1 ;;
      -h|--help) usage; exit 0 ;;
      --version) printf '%s\n' "brazo 0.2.0"; exit 0 ;;
      *) die "unknown option: $1 (see --help)" ;;
    esac
    shift
  done
}

normalize_profile() {
  case $PROFILE in
    dev)
      warn "profile 'dev' is deprecated; using 'toolchain'"
      PROFILE=toolchain
      ;;
    toolchain|lean) ;;
    *) die "unsupported profile: $PROFILE (use lean or toolchain)" ;;
  esac

  if (( NO_TOOLCHAIN )); then
    WITH_TOOLCHAIN=0
  elif [[ $PROFILE == lean ]]; then
    WITH_TOOLCHAIN=0
  else
    WITH_TOOLCHAIN=1
  fi
}

default_guest_user() {
  local candidate=""

  if [[ -n ${BRAZO_USER:-} ]]; then
    candidate=$BRAZO_USER
  fi

  if [[ -z $candidate && -r $HOME/.config/brazo/config ]]; then
    candidate=$(sed -n 's/^BRAZO_USER=//p' "$HOME/.config/brazo/config" | head -1)
  fi

  if [[ -z $candidate && -r $(state_dir)/answers.env ]]; then
    candidate=$(sed -n 's/^BRAZO_USER=//p' "$(state_dir)/answers.env" | head -1)
  fi

  if [[ -z $candidate && -n ${USER:-} ]]; then
    candidate=$USER
  fi

  # Termux exposes an Android UID such as u0_a123; it is not a useful guest
  # username. Fall back to a stable, friendly default instead.
  if [[ -n $candidate && $candidate != root && $candidate != u0_a* ]] &&
     [[ $candidate =~ ^[a-z_][a-z0-9_-]*$ ]]; then
    printf '%s\n' "$candidate"
  else
    printf 'brazo\n'
  fi
}

load_session_defaults() {
  local file line key value cfg_distro="" cfg_family=""
  file="$HOME/.config/brazo/config"
  [[ -r $file ]] || return 0

  while IFS='=' read -r key value; do
    value=${value%$'\r'}
    case $key in
      BRAZO_DISTRO) if (( ! NAME_EXPLICIT )) && [[ -n $value ]]; then NAME=$value; fi ;;
      BRAZO_DISTRO_ID) [[ -n $value ]] && cfg_distro=$value ;;
      BRAZO_DISTRO_FAMILY) [[ -n $value ]] && cfg_family=$value ;;
      BRAZO_GPU_MODE) if (( ! GPU_EXPLICIT )) && [[ -n $value ]]; then GPU_MODE=$value; fi ;;
      BRAZO_RESOLUTION) if (( ! RESOLUTION_EXPLICIT )) && [[ -n $value ]]; then RESOLUTION=$value; fi ;;
      BRAZO_DPI) if (( ! DPI_EXPLICIT )) && [[ -n $value ]]; then DPI=$value; fi ;;
      BRAZO_THEME) if (( ! THEME_EXPLICIT )) && [[ -n $value ]]; then THEME=$value; fi ;;
    esac
  done < "$file"
  if (( ! DISTRO_EXPLICIT )); then
    if [[ -n $cfg_distro ]]; then
      DISTRO=$cfg_distro
    elif [[ -n $cfg_family ]]; then
      # Older configs stored the distro id in BRAZO_DISTRO_FAMILY.
      DISTRO=$cfg_family
    fi
  fi
}

load_answers() {
  local file line key value
  file="$(state_dir)/answers.env"
  [[ -r $file ]] || return 0

  while IFS='=' read -r key value; do
    value=${value%$'\r'}
    case $key in
      BRAZO_DISTRO) (( DISTRO_EXPLICIT )) || DISTRO=$value ;;
      BRAZO_NAME) (( NAME_EXPLICIT )) || NAME=$value ;;
      BRAZO_USER) (( USER_EXPLICIT )) || USER_NAME=$value ;;
      BRAZO_PROFILE) (( PROFILE_EXPLICIT )) || PROFILE=$value ;;
      BRAZO_GPU_MODE) (( GPU_EXPLICIT )) || GPU_MODE=$value ;;
      BRAZO_RESOLUTION) (( RESOLUTION_EXPLICIT )) || RESOLUTION=$value ;;
      BRAZO_DPI) (( DPI_EXPLICIT )) || DPI=$value ;;
      BRAZO_THEME) (( THEME_EXPLICIT )) || THEME=$value ;;
      BRAZO_DOTFILES_SOURCE) (( DOTFILES_SOURCE_EXPLICIT )) || DOTFILES_SOURCE=$value ;;
      BRAZO_DOTFILES_BRANCH) (( DOTFILES_BRANCH_EXPLICIT )) || DOTFILES_BRANCH=$value ;;
    esac
  done < "$file"
}

resolve_defaults() {
  normalize_profile

  if [[ -z $USER_NAME ]]; then
    USER_NAME=$(default_guest_user)
  fi
  if [[ -z $NAME ]]; then
    NAME="brazo-$DISTRO"
  fi
  if [[ -z $DOTFILES_SOURCE ]]; then
    DOTFILES_SOURCE=auto
  fi
}

distro_family() {
  case ${1:-$DISTRO} in
    arch) printf 'arch' ;;
    *) printf 'debian' ;;
  esac
}

validate_config() {
  case $DISTRO in
    debian-testing|debian|arch) ;;
    *) die "unsupported distro: $DISTRO (use debian-testing, debian or arch)" ;;
  esac
  [[ -n $USER_NAME ]] || die "choose a Linux user: --user NAME"
  [[ $USER_NAME != root ]] || die "do not use root as the guest desktop user"
  [[ $USER_NAME =~ ^[a-z_][a-z0-9_-]*$ ]] || die "invalid Linux user name: $USER_NAME"
  case $PROFILE in lean|toolchain) ;; *) die "unsupported profile: $PROFILE (use lean or toolchain)" ;; esac
  case $GPU_MODE in auto|kgsl|llvmpipe|virgl) ;; *) die "unsupported GPU mode: $GPU_MODE" ;; esac
  [[ $RESOLUTION =~ ^[0-9]{3,5}x[0-9]{3,5}$ ]] || die "resolution must look like 1920x1200"
  [[ $DPI =~ ^[0-9]{2,3}$ ]] || die "DPI must be a number"
  [[ $THEME =~ ^[A-Za-z0-9._-]+$ ]] || die "invalid theme name: $THEME"
  [[ -f $ROOT_DIR/payload/themes/$THEME/colors.toml ]] || die "unknown theme: $THEME"
  [[ $NAME =~ ^[A-Za-z0-9][A-Za-z0-9._-]*$ ]] || die "invalid container name: $NAME"
  [[ $WITH_DOTFILES == 0 || $WITH_DOTFILES == 1 ]] || die "invalid dotfiles toggle: $WITH_DOTFILES"
  if (( DOTFILES_ONLY )) && (( ! WITH_DOTFILES )); then
    die "--dotfiles-only cannot be combined with --no-dotfiles"
  fi
  [[ $DOTFILES_UPDATE == 0 || $DOTFILES_UPDATE == 1 ]] || die "invalid dotfiles update toggle: $DOTFILES_UPDATE"
  if (( WITH_DOTFILES )); then
    [[ -n $DOTFILES_BRANCH ]] || die "dotfiles branch must not be empty"
    if [[ $DOTFILES_SOURCE != auto && $DOTFILES_SOURCE != *://* && $DOTFILES_SOURCE != git@* && ! -d $DOTFILES_SOURCE ]]; then
      die "dotfiles source is not a URL or directory: $DOTFILES_SOURCE"
    fi
  fi
  case $TUI_BACKEND in auto|gum|plain) ;; *) die "unsupported TUI backend: $TUI_BACKEND (use auto, gum or plain)" ;; esac
}

resolved_config() {
  cat <<EOF
distro:       $DISTRO
container:    $NAME
user:         $USER_NAME
profile:      $PROFILE
gpu:          $GPU_MODE
resolution:   $RESOLUTION
dpi:          $DPI
theme:        $THEME
dotfiles:     $([[ $WITH_DOTFILES == 1 ]] && printf '%s' "$DOTFILES_SOURCE" || printf 'disabled')
dotfiles ref: $DOTFILES_BRANCH
dotfiles upd: $([[ $DOTFILES_UPDATE == 1 ]] && printf yes || printf no)
dotfiles only: $([[ $DOTFILES_ONLY == 1 ]] && printf yes || printf no)
toolchain:    $([[ $WITH_TOOLCHAIN == 1 ]] && printf yes || printf no)
dry run:      $([[ $DRY_RUN == 1 ]] && printf yes || printf no)
EOF
}
