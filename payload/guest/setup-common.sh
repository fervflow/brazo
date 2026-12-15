#!/bin/bash
# Common guest files and configuration. Sourced by setup.sh as root.

BRAZO_THEME_ROOT=/usr/local/share/brazo/themes
BRAZO_LIB="$BRAZO_HOME/.local/lib/brazo"
BRAZO_BIN="$BRAZO_HOME/.local/bin"
BRAZO_CONFIG="$BRAZO_HOME/.config"

backup_if_exists() {
  local path=$1
  [[ -e $path || -L $path ]] || return 0
  cp -a -- "$path" "$path.brazo-backup-$(date +%Y%m%d-%H%M%S)" || true
}

install_nerd_font() {
  if fc-list 2>/dev/null | grep -qi 'JetBrainsMono Nerd Font'; then
    return 0
  fi
  local dest=/usr/local/share/fonts/JetBrainsMonoNF zip=/tmp/brazo-JetBrainsMono.zip
  install -d "$dest"
  if curl -fL https://github.com/ryanoasis/nerd-fonts/releases/latest/download/JetBrainsMono.zip -o "$zip"; then
    unzip -oq "$zip" -d "$dest" || echo "brazo: could not unpack the Nerd Font" >&2
    rm -f "$zip"
    fc-cache -f >/dev/null 2>&1 || true
  else
    rm -f "$zip"
    echo "brazo: could not download JetBrainsMono Nerd Font; the UI will fall back to a system font" >&2
  fi
}

backup_if_exists "$BRAZO_HOME/.Xresources"
backup_if_exists "$BRAZO_CONFIG/kitty/kitty.conf"
backup_if_exists "$BRAZO_CONFIG/alacritty/theme.toml"
backup_if_exists "$BRAZO_CONFIG/awesome/theme.lua"
backup_if_exists "$BRAZO_CONFIG/awesome/autostart.sh"
backup_if_exists "$BRAZO_CONFIG/picom/picom.conf"
backup_if_exists "$BRAZO_CONFIG/picom/picom-lean.conf"
backup_if_exists "$BRAZO_HOME/.bashrc"
backup_if_exists "$BRAZO_BIN/kitty"
backup_if_exists /usr/local/bin/kitty

install -d -o "$BRAZO_USER" -g "$BRAZO_USER" \
  "$BRAZO_BIN" "$BRAZO_LIB" \
  "$BRAZO_CONFIG/awesome" "$BRAZO_CONFIG/kitty" "$BRAZO_CONFIG/picom" \
  "$BRAZO_CONFIG/rofi" "$BRAZO_CONFIG/brazo" \
  "$BRAZO_HOME/Pictures/Wallpapers" "$BRAZO_HOME/Templates"

install_nerd_font

if command -v gdk-pixbuf-query-loaders >/dev/null 2>&1; then
  gdk-pixbuf-query-loaders --update-cache >/dev/null 2>&1 || true
fi

install -d "$BRAZO_THEME_ROOT" /usr/local/share/brazo /usr/local/bin
cp -a "$BRAZO_PAYLOAD/themes/." "$BRAZO_THEME_ROOT/"
install -m 0644 "$BRAZO_PAYLOAD/guest/packages.tsv" /usr/local/share/brazo/packages.tsv
install -m 0644 "$BRAZO_PAYLOAD/guest/code-wrapper" /usr/local/share/brazo/code-wrapper
install -m 0755 "$BRAZO_PAYLOAD/guest/helium-wrapper" /usr/local/share/brazo/helium-wrapper
install -m 0755 "$BRAZO_PAYLOAD/guest/chromium-wrapper" /usr/local/share/brazo/chromium-wrapper
install -m 0755 "$BRAZO_PAYLOAD/guest/chromium-wrapper" /usr/local/bin/chromium

install -m 0755 "$BRAZO_PAYLOAD/guest/kitty-wrapper" "$BRAZO_BIN/kitty"
install -m 0755 "$BRAZO_PAYLOAD/guest/kitty-wrapper" /usr/local/bin/kitty
install -m 0755 "$BRAZO_PAYLOAD/guest/chromium-wrapper" "$BRAZO_BIN/chromium"
install -m 0755 "$BRAZO_PAYLOAD/guest/start-awesome" "$BRAZO_BIN/start-awesome"
install -m 0755 "$BRAZO_PAYLOAD/guest/brazo-theme" "$BRAZO_BIN/brazo-theme"
install -m 0755 "$BRAZO_PAYLOAD/guest/brazo-theme" /usr/local/bin/brazo-theme
install -m 0755 "$BRAZO_PAYLOAD/guest/brazo-settings" /usr/local/bin/brazo-settings
install -m 0755 "$BRAZO_PAYLOAD/guest/brazo-packages" /usr/local/bin/brazo-packages
install -m 0755 "$BRAZO_PAYLOAD/guest/brazo-mesa" /usr/local/bin/brazo-mesa
install -m 0755 "$BRAZO_PAYLOAD/guest/brazo-doctor" "$BRAZO_BIN/brazo-doctor"
install -m 0755 "$BRAZO_PAYLOAD/guest/theme-to-awesome.py" "$BRAZO_LIB/theme-to-awesome.py"
install -m 0755 "$BRAZO_PAYLOAD/guest/configure-awesome.py" "$BRAZO_LIB/configure-awesome.py"
install -d -o "$BRAZO_USER" -g "$BRAZO_USER" "$BRAZO_HOME/.local/share/applications"
cat > "$BRAZO_HOME/.local/share/applications/brazo-settings.desktop" <<'EOF'
[Desktop Entry]
Type=Application
Name=Brazo Settings
Comment=Theme and wallpaper
Exec=xfce4-terminal -e brazo-settings
Icon=preferences-desktop-theme
Terminal=false
Categories=Settings;DesktopSettings;
Keywords=theme;wallpaper;brazo;
StartupNotify=true
EOF
chown "$BRAZO_USER:$BRAZO_USER" "$BRAZO_HOME/.local/share/applications/brazo-settings.desktop"

install -m 0644 "$BRAZO_PAYLOAD/guest/awesome/theme.lua" "$BRAZO_CONFIG/awesome/theme.lua"
install -m 0755 "$BRAZO_PAYLOAD/guest/awesome/autostart.sh" "$BRAZO_CONFIG/awesome/autostart.sh"
install -m 0644 "$BRAZO_PAYLOAD/guest/picom.conf" "$BRAZO_CONFIG/picom/picom.conf"
install -m 0644 "$BRAZO_PAYLOAD/guest/picom-lean.conf" "$BRAZO_CONFIG/picom/picom-lean.conf"

CODE_BIN=""
if [[ -x /usr/share/code/bin/code ]]; then
  CODE_BIN=/usr/share/code/bin/code
elif [[ -x /opt/VSCode-linux-arm64/bin/code ]]; then
  CODE_BIN=/opt/VSCode-linux-arm64/bin/code
fi
if [[ -n $CODE_BIN ]]; then
  sed "s|@CODE_BIN@|$CODE_BIN|" "$BRAZO_PAYLOAD/guest/code-wrapper" > "$BRAZO_BIN/code"
  chmod 0755 "$BRAZO_BIN/code"
  install -d -o "$BRAZO_USER" -g "$BRAZO_USER" "$BRAZO_HOME/.local/share/applications"
  rm -f "$BRAZO_HOME/.local/share/applications/code.desktop"
  cat > "$BRAZO_HOME/.local/share/applications/com.microsoft.VSCode.desktop" <<EOF
[Desktop Entry]
Name=Visual Studio Code
Comment=Code Editing. Redefined.
GenericName=Text Editor
Exec=$BRAZO_BIN/code %F
Icon=vscode
Type=Application
StartupNotify=false
StartupWMClass=com.microsoft.VSCode
Categories=TextEditor;Development;IDE;
MimeType=application/x-code-workspace;
Actions=new-empty-window;
Keywords=vscode;

[Desktop Action new-empty-window]
Name=New Empty Window
Exec=$BRAZO_BIN/code --new-window %F
Icon=vscode
EOF
  cat > "$BRAZO_HOME/.local/share/applications/com.microsoft.VSCode.UrlHandler.desktop" <<EOF
[Desktop Entry]
Name=Visual Studio Code - URL Handler
Comment=Code Editing. Redefined.
GenericName=Text Editor
Exec=$BRAZO_BIN/code --open-url %U
Icon=vscode
Type=Application
NoDisplay=true
StartupNotify=true
Categories=Utility;TextEditor;Development;IDE;
MimeType=x-scheme-handler/vscode;
Keywords=vscode;
EOF
  chown "$BRAZO_USER:$BRAZO_USER" \
    "$BRAZO_HOME/.local/share/applications/com.microsoft.VSCode.desktop" \
    "$BRAZO_HOME/.local/share/applications/com.microsoft.VSCode.UrlHandler.desktop"
fi

if [[ -x /usr/bin/chromium ]]; then
  cat > "$BRAZO_HOME/.local/share/applications/chromium.desktop" <<EOF
[Desktop Entry]
Version=1.0
Name=Chromium Web Browser
GenericName=Web Browser
Comment=Access the Internet
Exec=$BRAZO_BIN/chromium %U
Icon=chromium
Terminal=false
Type=Application
Categories=Network;WebBrowser;
StartupNotify=true
StartupWMClass=chromium
EOF
  chown "$BRAZO_USER:$BRAZO_USER" "$BRAZO_HOME/.local/share/applications/chromium.desktop"
fi

if [[ ! -f $BRAZO_CONFIG/awesome/rc.lua ]]; then
  if [[ -f /etc/xdg/awesome/rc.lua ]]; then
    install -m 0644 /etc/xdg/awesome/rc.lua "$BRAZO_CONFIG/awesome/rc.lua"
  else
    echo "brazo: /etc/xdg/awesome/rc.lua is missing; install the awesome package" >&2
    exit 1
  fi
fi

python3 "$BRAZO_LIB/configure-awesome.py" --file "$BRAZO_CONFIG/awesome/rc.lua"

if [[ ! -f $BRAZO_HOME/.Xresources ]]; then
  cat > "$BRAZO_HOME/.Xresources" <<EOF
Xft.dpi: $BRAZO_DPI
Xft.antialias: 1
Xft.hinting: 1
Xft.hintstyle: hintslight
Xft.rgba: none
Xcursor.size: 32
EOF
elif ! grep -qi '^Xft\.dpi' "$BRAZO_HOME/.Xresources"; then
  printf '\n! brazo\nXft.dpi: %s\n' "$BRAZO_DPI" >> "$BRAZO_HOME/.Xresources"
fi

if [[ ! -f $BRAZO_CONFIG/kitty/kitty.conf ]]; then
  : > "$BRAZO_CONFIG/kitty/kitty.conf"
fi
if ! grep -Fq 'include ~/.config/kitty/brazo-theme.conf' "$BRAZO_CONFIG/kitty/kitty.conf"; then
  cat >> "$BRAZO_CONFIG/kitty/kitty.conf" <<'EOF'

# >>> brazo theme >>>
include ~/.config/kitty/brazo-theme.conf
# <<< brazo theme <<<
EOF
fi

cat > "$BRAZO_CONFIG/rofi/config.rasi" <<'EOF'
@import "brazo.rasi"

configuration {
    modi: "drun,run,window,ssh";
    terminal: "kitty";
    ssh-client: "ssh";
    show-icons: false;
    drun-match-fields: "name,generic,exec,categories,keywords,comment";
    drun-display-format: "{name}  <span size='small' weight='light'>{comment}</span>";
    display-drun: "Apps";
    display-run: "Run";
    display-window: "Windows";
    display-ssh: "SSH";
    font: "JetBrainsMono Nerd Font 12";
}
EOF

cat > "$BRAZO_CONFIG/brazo/session.env" <<EOF
# Generated by brazo; edit freely.
BRAZO_GPU_MODE=$BRAZO_GPU_MODE
EOF

if ! grep -Fq '# >>> brazo path >>>' "$BRAZO_HOME/.bashrc" 2>/dev/null; then
  cat >> "$BRAZO_HOME/.bashrc" <<'EOF'

# >>> brazo path >>>
case ":$PATH:" in
  *":$HOME/.local/bin:"*) ;;
  *) export PATH="$HOME/.local/bin:$PATH" ;;
esac
# <<< brazo path <<<
EOF
fi

if ! grep -Fq '# >>> brazo mise shims >>>' "$BRAZO_HOME/.bashrc" 2>/dev/null; then
  cat >> "$BRAZO_HOME/.bashrc" <<'EOF'

# >>> brazo mise shims >>>
case ":$PATH:" in
  *":$HOME/.local/share/mise/shims:"*) ;;
  *) export PATH="$HOME/.local/share/mise/shims:$PATH" ;;
esac
# <<< brazo mise shims <<<
EOF
fi

if ! grep -Fq 'brazo-theme.conf' "$BRAZO_CONFIG/kitty/kitty.conf"; then
  echo "brazo: kitty include missing" >&2
fi

# Generate the initial palette and wallpaper pointer.
python3 "$BRAZO_LIB/theme-to-awesome.py" \
  --theme-dir "$BRAZO_THEME_ROOT" \
  --name "$BRAZO_THEME" \
  --home "$BRAZO_HOME"

if HOME="$BRAZO_HOME" awesome -c "$BRAZO_CONFIG/awesome/rc.lua" -k; then
  echo "brazo: Awesome config validates"
else
  echo "brazo: Awesome config did not validate; inspect $BRAZO_CONFIG/awesome/rc.lua" >&2
fi

chown -R "$BRAZO_USER:$BRAZO_USER" \
  "$BRAZO_HOME/.local" "$BRAZO_HOME/.config" "$BRAZO_HOME/.Xresources" "$BRAZO_HOME/.bashrc" "$BRAZO_HOME/Pictures"
