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
  adwaita-icon-theme gnome-themes-extra librsvg \
  fontconfig noto-fonts noto-fonts-emoji ttf-liberation ttf-dejavu ttf-jetbrains-mono-nerd \
  kitty xfce4-terminal \
  zsh fzf ripgrep fd bat eza zoxide pkgfile expac \
  jq htop procps-ng psmisc less file tree rsync openssh python

# Optional: Arch Linux ARM may lag or omit these.
pacman -S --needed --noconfirm vulkan-freedreno 2>/dev/null || true

if [[ $BRAZO_PROFILE == toolchain && ${BRAZO_WITH_TOOLCHAIN:-1} != 0 ]]; then
  pacman -S --needed --noconfirm \
    python python-pipx gtk3 nss alsa-lib libxkbfile libsecret libxss libxtst libxkbcommon \
    at-spi2-core
fi

sed -i 's/^#en_US.UTF-8/en_US.UTF-8/' /etc/locale.gen
locale-gen
printf 'LANG=en_US.UTF-8\n' > /etc/locale.conf

if ! id "$BRAZO_USER" >/dev/null 2>&1; then
  useradd -U -m -G wheel -s /bin/bash "$BRAZO_USER"
else
  usermod -s /bin/bash "$BRAZO_USER" 2>/dev/null || true
  usermod -aG wheel "$BRAZO_USER" 2>/dev/null || true
fi

if ! getent group "$BRAZO_USER" >/dev/null 2>&1; then
  groupadd "$BRAZO_USER"
fi
usermod -g "$BRAZO_USER" "$BRAZO_USER" 2>/dev/null || true

printf '%%wheel ALL=(ALL:ALL) NOPASSWD: ALL\n' > "/etc/sudoers.d/10-$BRAZO_USER"
chmod 440 "/etc/sudoers.d/10-$BRAZO_USER"

install -d -o "$BRAZO_USER" -g "$BRAZO_USER" "$BRAZO_HOME"
