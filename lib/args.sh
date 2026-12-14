#!/usr/bin/env bash
# shellcheck shell=bash
#
# Command-line parsing and resolved configuration.

DISTRO=${DISTRO:-debian}
NAME=${NAME:-}
USER_NAME=${USER_NAME:-}
PROFILE=${PROFILE:-dev}
PROFILE_EXPLICIT=${PROFILE_EXPLICIT:-0}
NO_DEV=${NO_DEV:-0}
GPU_MODE=${GPU_MODE:-auto}
RESOLUTION=${RESOLUTION:-1920x1200}
DPI=${DPI:-120}
DOTFILES_SOURCE=${DOTFILES_SOURCE:-auto}
DOTFILES_BRANCH=${DOTFILES_BRANCH:-master}
WITH_DOTFILES=${WITH_DOTFILES:-1}
WITH_DEV=${WITH_DEV:-1}
SKIP_STORAGE=${SKIP_STORAGE:-0}
ADB_SERIAL=${ADB_SERIAL:-}

usage() {
  cat <<'EOF'
Usage: ./install.sh [options]

Install a lean Linux development desktop in Termux + proot + Termux:X11.

Options:
  --distro debian|arch      Guest distribution (default: debian)
  --name NAME               Container name (default: slate-debian / slate-arch)
  --user NAME               Linux user inside the guest (required)
  --profile lean|dev|full   Package/tool profile (default: dev)
  --gpu auto|kgsl|llvmpipe  Initial GPU policy (default: auto)
  --resolution WxH          Termux:X11 X root (default: 1920x1200)
  --dpi N                   X11 DPI (default: 120)
  --dotfiles PATH|URL|auto  Dotfiles source (default: auto; local path, else GitHub)
  --dotfiles-branch NAME    Branch for a remote dotfiles clone
  --no-dotfiles             Do not install dotfiles
  --no-dev                  Skip mise toolchains, Playwright and opencode
  --skip-storage            Do not run termux-setup-storage
  --skip-termux             Assume Termux packages are already installed
  --skip-android            Do not try adb-based Android settings
  --adb-serial SERIAL       Pick one adb device
  --recreate                Remove and recreate an existing slate container
  -n, --dry-run             Print actions without changing anything
  -y, --yes                 Answer yes to prompts
      --force               Replace conflicting files after backing them up
      --verbose             Print commands
      --no-color            Disable colors
  -h, --help                Show this help
      --version             Show version

Profiles:
  lean  X11 + Awesome + terminal + shell + git. No editor/toolchains.
  dev   lean + mise (Node/Python/pnpm) + Playwright Chromium + opencode.
  full  dev + VS Code, Firefox, mpv, zathura + PDF backend and imv.

After the first boot, slate-packages installs or removes optional apps and
slate-settings switches the theme and wallpaper.

Examples:
  ./install.sh --dry-run --profile dev --user yourname
  ./install.sh --distro debian --profile dev --user yourname
  ./install.sh --distro arch --profile lean --gpu llvmpipe --user yourname
  ./install.sh --profile dev --user yourname --dotfiles /home/fer/Projects/dotfiles
EOF
}

parse_args() {
  while (( $# > 0 )); do
    case $1 in
      --distro) shift; DISTRO=${1:-}; [[ -n $DISTRO ]] || die "--distro needs a value" ;;
      --name) shift; NAME=${1:-}; [[ -n $NAME ]] || die "--name needs a value" ;;
      --user) shift; USER_NAME=${1:-}; [[ -n $USER_NAME ]] || die "--user needs a value" ;;
      --profile) shift; PROFILE=${1:-}; PROFILE_EXPLICIT=1; [[ -n $PROFILE ]] || die "--profile needs a value" ;;
      --gpu) shift; GPU_MODE=${1:-}; [[ -n $GPU_MODE ]] || die "--gpu needs a value" ;;
      --resolution) shift; RESOLUTION=${1:-}; [[ -n $RESOLUTION ]] || die "--resolution needs a value" ;;
      --dpi) shift; DPI=${1:-}; [[ -n $DPI ]] || die "--dpi needs a value" ;;
      --dotfiles) shift; DOTFILES_SOURCE=${1:-}; [[ -n $DOTFILES_SOURCE ]] || die "--dotfiles needs a value" ;;
      --dotfiles-branch) shift; DOTFILES_BRANCH=${1:-}; [[ -n $DOTFILES_BRANCH ]] || die "--dotfiles-branch needs a value" ;;
      --no-dotfiles) WITH_DOTFILES=0 ;;
      --no-dev) NO_DEV=1 ;;
      --skip-storage) SKIP_STORAGE=1 ;;
      --skip-termux) SKIP_TERMUX=1 ;;
      --skip-android) SKIP_ANDROID=1 ;;
      --adb-serial) shift; ADB_SERIAL=${1:-}; [[ -n $ADB_SERIAL ]] || die "--adb-serial needs a value" ;;
      --recreate) RECREATE=1 ;;
      -n|--dry-run) DRY_RUN=1 ;;
      -y|--yes) YES=1 ;;
      --force) FORCE=1 ;;
      --verbose) VERBOSE=1 ;;
      --no-color) NO_COLOR=1 ;;
      -h|--help) usage; exit 0 ;;
      --version) printf '%s\n' "slate 0.1.0"; exit 0 ;;
      *) die "unknown option: $1 (see --help)" ;;
    esac
    shift
  done

  case $DISTRO in debian|arch) ;; *) die "unsupported distro: $DISTRO (use debian or arch)" ;; esac
  [[ -n $USER_NAME ]] || die "choose a Linux user: --user NAME (there is no default)"
  [[ $USER_NAME =~ ^[a-z_][a-z0-9_-]*$ ]] || die "invalid Linux user name: $USER_NAME"
  case $PROFILE in lean|dev|full) ;; *) die "unsupported profile: $PROFILE (use lean, dev or full)" ;; esac
  case $GPU_MODE in auto|kgsl|llvmpipe|virgl) ;; *) die "unsupported GPU mode: $GPU_MODE" ;; esac
  [[ $RESOLUTION =~ ^[0-9]{3,5}x[0-9]{3,5}$ ]] || die "resolution must look like 1920x1200"
  [[ $DPI =~ ^[0-9]{2,3}$ ]] || die "DPI must be a number"
  if [[ -z $NAME ]]; then
    NAME="slate-$DISTRO"
  fi
  [[ $NAME =~ ^[A-Za-z0-9][A-Za-z0-9._-]*$ ]] || die "invalid container name: $NAME"

  if (( ! PROFILE_EXPLICIT )); then
    info "profile: dev (default; use --profile lean|full to change)"
  fi

  if (( NO_DEV )); then
    WITH_DEV=0
  elif [[ $PROFILE == lean ]]; then
    WITH_DEV=0
  else
    WITH_DEV=1
  fi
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
dotfiles:     $([[ $WITH_DOTFILES == 1 ]] && printf '%s' "$DOTFILES_SOURCE" || printf 'disabled')
dotfiles ref: $DOTFILES_BRANCH
dry run:      $([[ $DRY_RUN == 1 ]] && printf yes || printf no)
EOF
}
