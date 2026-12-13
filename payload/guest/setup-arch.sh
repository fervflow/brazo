#!/bin/bash
# Arch Linux ARM guest package setup. Sourced by setup.sh as root.

# proot cannot report real mount points, so disk-space checks fail.

if command -v getent >/dev/null 2>&1 && ! timeout 5 getent hosts archlinux.org >/dev/null 2>&1; then
  printf 'nameserver 1.1.1.1\nnameserver 8.8.8.8\n' > /etc/resolv.conf
fi
sed -i 's/^CheckSpace/#CheckSpace/' /etc/pacman.conf

# Newer pacman sandboxes downloads in a way proot cannot provide.
grep -q '^DisableSandbox' /etc/pacman.conf || \
  sed -i '/^\[options\]/a DisableSandbox' /etc/pacman.conf

pacman-key --init
pacman-key --populate archlinuxarm
pacman -Syu --noconfirm

pacman -S --needed --noconfirm \
  sudo base-devel git nano curl wget unzip xz \
  dbus xorg-xauth xorg-xrdb xorg-xsetroot xorg-xset xorg-xrandr xorg-setxkbmap \
  xorg-xkbcomp xorg-xev xorg-xdpyinfo xorg-xprop xkeyboard-config \
  xdg-utils xdg-user-dirs xclip xsel xdotool \
  mesa mesa-utils vulkan-tools \
  awesome picom rofi feh lxappearance pcmanfm pavucontrol libpulse \
  adwaita-icon-theme gnome-themes-extra \
  fontconfig noto-fonts noto-fonts-emoji ttf-liberation ttf-dejavu \
  kitty alacritty xfce4-terminal \
  zsh fzf ripgrep fd bat eza zoxide neovim python-pygments pkgfile expac \
  jq htop procps-ng psmisc less file tree rsync openssh

# Optional: Arch Linux ARM may lag or omit these.
pacman -S --needed --noconfirm vulkan-freedreno 2>/dev/null || true

if [[ $SLATE_PROFILE != lean && ${SLATE_WITH_DEV:-1} != 0 ]]; then
  pacman -S --needed --noconfirm \
    python python-pipx gtk3 nss alsa-lib libxkbfile libsecret libxss libxtst libxkbcommon \
    at-spi2-core
fi

if [[ $SLATE_PROFILE == full ]]; then
  for pkg in firefox mpv zathura zathura-pdf-poppler imv; do
    pacman -S --needed --noconfirm "$pkg" 2>/dev/null || echo "slate: optional full-profile package skipped: $pkg" >&2
  done
fi

if [[ $SLATE_PROFILE != lean && ${SLATE_WITH_DEV:-1} != 0 ]]; then
  echo "slate: installing VS Code (arm64 tarball)"
  mkdir -p /opt
  if curl -fL "https://code.visualstudio.com/sha/download?build=stable&os=linux-arm64" \
      -o /tmp/vscode-arm64.tar.gz; then
    tar -xzf /tmp/vscode-arm64.tar.gz -C /opt || echo "slate: VS Code extract failed" >&2
    rm -f /tmp/vscode-arm64.tar.gz
  else
    echo "slate: VS Code download failed; install it later" >&2
  fi
fi

sed -i 's/^#en_US.UTF-8/en_US.UTF-8/' /etc/locale.gen
locale-gen
printf 'LANG=en_US.UTF-8\n' > /etc/locale.conf

if ! id "$SLATE_USER" >/dev/null 2>&1; then
  useradd -m -G wheel -s /bin/bash "$SLATE_USER"
else
  usermod -s /bin/bash "$SLATE_USER" 2>/dev/null || true
  usermod -aG wheel "$SLATE_USER" 2>/dev/null || true
fi

printf '%%wheel ALL=(ALL:ALL) NOPASSWD: ALL\n' > "/etc/sudoers.d/10-$SLATE_USER"
chmod 440 "/etc/sudoers.d/10-$SLATE_USER"

install -d -o "$SLATE_USER" -g "$SLATE_USER" "$SLATE_HOME"
