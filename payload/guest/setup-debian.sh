#!/bin/bash
# Debian 13 guest package setup. Sourced by setup.sh as root.

export DEBIAN_FRONTEND=noninteractive

if command -v getent >/dev/null 2>&1 && ! timeout 5 getent hosts deb.debian.org >/dev/null 2>&1; then
  printf 'nameserver 1.1.1.1\nnameserver 8.8.8.8\n' > /etc/resolv.conf
fi

echo 'force-unsafe-io' > /etc/dpkg/dpkg.cfg.d/90-proot-unsafe-io

# There is no systemd in the guest; refuse service starts instead of letting
# package postinst scripts fail on them.
printf '#!/bin/sh\nexit 101\n' > /usr/sbin/policy-rc.d
chmod 0755 /usr/sbin/policy-rc.d

apt-get update
apt-get install -y --no-install-recommends \
  sudo locales tzdata curl wget ca-certificates gnupg xz-utils unzip git nano \
  dbus dbus-bin xauth x11-xserver-utils x11-xkb-utils x11-utils xkb-data \
  xdg-utils xdg-user-dirs xclip xsel xdotool \
  libgl1 libegl1 libgbm1 libgl1-mesa-dri mesa-utils mesa-vulkan-drivers \
  vulkan-tools glmark2-x11 \
  awesome picom rofi feh lxappearance pcmanfm pavucontrol pulseaudio-utils \
  adwaita-icon-theme gnome-themes-extra \
  fontconfig fonts-noto-core fonts-noto-color-emoji fonts-liberation fonts-dejavu \
  kitty alacritty xfce4-terminal \
  zsh fzf ripgrep fd-find bat eza zoxide neovim python3-pygments command-not-found \
  jq htop procps psmisc less file tree rsync openssh-client

# Optional package: not present in every point release.
apt-get install -y --no-install-recommends glmark2-es2-x11 2>/dev/null || true

if [[ $SLATE_PROFILE != lean && ${SLATE_WITH_DEV:-1} != 0 ]]; then
  apt-get install -y --no-install-recommends \
    build-essential python3-venv python3-pip pipx \
    libnss3 libatk-bridge2.0-0 libatk1.0-0 libcups2 libdrm2 libxkbcommon0 \
    libxcomposite1 libxdamage1 libxfixes3 libxrandr2 libgbm1 libpango-1.0-0 \
    libcairo2 2>/dev/null || true

  # Debian 13 uses the t64 transition for ALSA.
  apt-get install -y --no-install-recommends libasound2t64 2>/dev/null || \
    apt-get install -y --no-install-recommends libasound2 2>/dev/null || true
fi

if [[ $SLATE_PROFILE == full ]]; then
  for pkg in firefox-esr mpv zathura zathura-pdf-poppler imv; do
    apt-get install -y --no-install-recommends "$pkg" 2>/dev/null || echo "slate: optional full-profile package skipped: $pkg" >&2
  done
fi

if [[ $SLATE_PROFILE != lean && ${SLATE_WITH_DEV:-1} != 0 ]]; then
  echo "slate: installing VS Code (arm64)"
  if curl -fL "https://code.visualstudio.com/sha/download?build=stable&os=linux-deb-arm64" \
      -o /tmp/code_arm64.deb; then
    apt-get install -y /tmp/code_arm64.deb || echo "slate: VS Code install failed; install it later" >&2
    rm -f /tmp/code_arm64.deb
  else
    echo "slate: VS Code download failed; install it later" >&2
  fi
fi

sed -i 's/^# *en_US.UTF-8/en_US.UTF-8/' /etc/locale.gen
locale-gen
update-locale LANG=en_US.UTF-8

if ! id "$SLATE_USER" >/dev/null 2>&1; then
  useradd -m -s /bin/bash -G sudo "$SLATE_USER"
else
  usermod -s /bin/bash "$SLATE_USER" 2>/dev/null || true
  usermod -aG sudo "$SLATE_USER" 2>/dev/null || true
fi

printf '%s ALL=(ALL) NOPASSWD:ALL\n' "$SLATE_USER" > "/etc/sudoers.d/90-$SLATE_USER"
chmod 440 "/etc/sudoers.d/90-$SLATE_USER"

install -d -o "$SLATE_USER" -g "$SLATE_USER" "$SLATE_HOME"
