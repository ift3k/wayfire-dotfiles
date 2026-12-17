#!/usr/bin/env bash
# ==============================================================================
# Debian 13 (Trixie) -> Lean Wayfire Workstation Bootstrap & Tuning Script
# Repo: https://github.com/ift3k/wayfire-dotfiles
#
# Usage (fresh Debian netinst, no DE):
#   git clone https://github.com/ift3k/wayfire-dotfiles.git ~/wayfire-dotfiles
#   cd ~/wayfire-dotfiles && ./bootstrap.sh
#
# Or directly via curl:
#   curl -fsSL https://raw.githubusercontent.com/ift3k/wayfire-dotfiles/main/bootstrap.sh | bash
#
# Optional flags:
#   --skip-mirror   Skip netselect-apt mirror benchmarking
#   --skip-apps     Skip third-party GUI apps (Brave, Chrome, Discord, etc.)
#   --skip-virt     Skip Docker & KVM/QEMU installation
#   --skip-tuning   Skip zram, sysctl, initramfs, journald, and 15-day timer
# ==============================================================================
set -euo pipefail

REPO_URL="https://github.com/ift3k/wayfire-dotfiles.git"
SKIP_MIRROR=0
SKIP_APPS=0
SKIP_VIRT=0
SKIP_TUNING=0

for arg in "$@"; do
  case "$arg" in
    --skip-mirror) SKIP_MIRROR=1 ;;
    --skip-apps)   SKIP_APPS=1 ;;
    --skip-virt)   SKIP_VIRT=1 ;;
    --skip-tuning) SKIP_TUNING=1 ;;
    -h|--help)
      sed -n '2,19p' "$0"
      exit 0
      ;;
    *)
      echo "Unknown option: $arg" >&2
      exit 1
      ;;
  esac
done

log()  { printf '\n\033[1;36m==> %s\033[0m\n' "$*"; }
warn() { printf '\033[1;33m[WARN]\033[0m %s\n' "$*" >&2; }
ok()   { printf '\033[1;32m[OK]\033[0m %s\n' "$*"; }

run_with_tty() {
  if [[ -r /dev/tty ]]; then
    "$@" < /dev/tty
  else
    "$@"
  fi
}

if [[ "${EUID:-$(id -u)}" -eq 0 ]]; then
  log "Running as root — bootstrapping sudo and handing off to your normal user..."
  export DEBIAN_FRONTEND=noninteractive
  apt-get update -qq
  apt-get install -y -qq sudo git curl wget ca-certificates
  TARGET_USER="${TARGET_USER:-$(awk -F: '$3 >= 1000 && $3 < 65534 && $7 !~ /(nologin|false)$/ {print $1; exit}' /etc/passwd)}"
  if [[ -z "$TARGET_USER" ]]; then
    echo "No non-root user found. Create one first (adduser <name>) or pass TARGET_USER=<name>." >&2
    exit 1
  fi
  usermod -aG sudo "$TARGET_USER"
  TARGET_HOME="$(getent passwd "$TARGET_USER" | cut -d: -f6)"
  if [[ -d "$TARGET_HOME/wayfire-dotfiles/.git" ]]; then
    su - "$TARGET_USER" -c "git -C '$TARGET_HOME/wayfire-dotfiles' pull --ff-only"
  else
    su - "$TARGET_USER" -c "git clone '$REPO_URL' '$TARGET_HOME/wayfire-dotfiles'"
  fi
  ok "Added $TARGET_USER to sudo group. Launching bootstrap as $TARGET_USER..."
  if [[ -r /dev/tty ]]; then
    exec su - "$TARGET_USER" -c "bash '$TARGET_HOME/wayfire-dotfiles/bootstrap.sh' $(printf '%q ' "$@")" < /dev/tty
  else
    exec su - "$TARGET_USER" -c "bash '$TARGET_HOME/wayfire-dotfiles/bootstrap.sh' $(printf '%q ' "$@")"
  fi
fi

# Non-root user: auto-install sudo & add user to sudo group if missing (Debian netinst with root password)
if ! command -v sudo >/dev/null 2>&1 || ! id -nG "$USER" | grep -qw sudo; then
  log "sudo missing or $USER not in sudo group — enter root password once to fix automatically..."
  run_with_tty su - root -c "DEBIAN_FRONTEND=noninteractive apt-get update -qq && DEBIAN_FRONTEND=noninteractive apt-get install -y -qq sudo git curl wget ca-certificates && usermod -aG sudo '$USER'"
  ok "sudo installed and $USER added to sudo group."
  # Clone now if piped, then re-exec inside 'sg sudo' so no logout/login is required
  if [[ -z "${BASH_SOURCE[0]:-}" || ! -f "${BASH_SOURCE[0]:-}" || ! -f "$(dirname "${BASH_SOURCE[0]:-/}")/wayfire/wayfire.ini" ]]; then
    if [[ -d "$HOME/wayfire-dotfiles/.git" ]]; then
      git -C "$HOME/wayfire-dotfiles" pull --ff-only
    else
      git clone "$REPO_URL" "$HOME/wayfire-dotfiles"
    fi
    if [[ -r /dev/tty ]]; then
      exec sg sudo -c "bash '$HOME/wayfire-dotfiles/bootstrap.sh' $(printf '%q ' "$@")" < /dev/tty
    else
      exec sg sudo -c "bash '$HOME/wayfire-dotfiles/bootstrap.sh' $(printf '%q ' "$@")"
    fi
  else
    SCRIPT_SELF="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/$(basename "${BASH_SOURCE[0]}")"
    if [[ -r /dev/tty ]]; then
      exec sg sudo -c "bash '$SCRIPT_SELF' $(printf '%q ' "$@")" < /dev/tty
    else
      exec sg sudo -c "bash '$SCRIPT_SELF' $(printf '%q ' "$@")"
    fi
  fi
fi

# Refresh sudo upfront (use /dev/tty so curl/wget | bash can prompt cleanly)
run_with_tty sudo -v

# If piped via curl/wget | bash, clone repo first and re-exec from local clone
SCRIPT_DIR=""
if [[ -n "${BASH_SOURCE[0]:-}" && -f "${BASH_SOURCE[0]}" ]]; then
  SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
fi

if [[ -z "$SCRIPT_DIR" || ! -f "$SCRIPT_DIR/wayfire/wayfire.ini" ]]; then
  log "Cloning wayfire-dotfiles into $HOME/wayfire-dotfiles..."
  sudo apt-get update -qq
  sudo apt-get install -y -qq git curl wget ca-certificates
  if [[ -d "$HOME/wayfire-dotfiles/.git" ]]; then
    git -C "$HOME/wayfire-dotfiles" pull --ff-only
  else
    git clone "$REPO_URL" "$HOME/wayfire-dotfiles"
  fi
  if [[ -r /dev/tty ]]; then
    exec bash "$HOME/wayfire-dotfiles/bootstrap.sh" "$@" < /dev/tty
  else
    exec bash "$HOME/wayfire-dotfiles/bootstrap.sh" "$@"
  fi
fi

DOTFILES_DIR="$SCRIPT_DIR"
export DEBIAN_FRONTEND=noninteractive

# Helper: install only packages that have a real installable candidate in APT repos
apt_install_available() {
  local to_install=()
  local pkg cand
  for pkg in "$@"; do
    cand="$(apt-cache policy "$pkg" 2>/dev/null | awk '/Candidate:/ {print $2; exit}')"
    if [[ -n "$cand" && "$cand" != "(none)" ]]; then
      to_install+=("$pkg")
    else
      warn "Package has no installable candidate (skipping): $pkg"
    fi
  done
  if ((${#to_install[@]} > 0)); then
    sudo apt-get install -y "${to_install[@]}"
  fi
}

# Helper: check if systemd unit exists
unit_exists() {
  systemctl list-unit-files "$1" 2>/dev/null | awk '{print $1}' | grep -qx "$1"
}

# Helper: idempotently append KEY=VALUE to /etc/environment
ensure_etc_env() {
  local line="$1"
  local key="${line%%=*}"
  sudo touch /etc/environment
  if grep -q "^${key}=" /etc/environment 2>/dev/null; then
    sudo sed -i "s|^${key}=.*|${line}|" /etc/environment
  else
    echo "$line" | sudo tee -a /etc/environment >/dev/null
  fi
}

# ==============================================================================
# 1. Bloat Locks (APT Recommends & dpkg nodoc/nolocale) + Fastest Debian Mirror
# ==============================================================================
log "1/8: Locking APT/dpkg against bloat, installing Synaptic & fastest mirror..."

sudo tee /etc/apt/apt.conf.d/99norecommends >/dev/null <<'EOF'
APT::Install-Recommends "false";
APT::Install-Suggests "false";
EOF

sudo tee /etc/dpkg/dpkg.cfg.d/01_nodoc >/dev/null <<'EOF'
path-exclude=/usr/share/doc/*
path-include=/usr/share/doc/*/copyright
path-exclude=/usr/share/locale/*
path-include=/usr/share/locale/en*
path-include=/usr/share/locale/locale.alias
EOF
ok "Configured 99norecommends and 01_nodoc."

# Ensure contrib, non-free, and non-free-firmware are enabled in existing sources
if [[ -f /etc/apt/sources.list ]]; then
  sudo sed -i -E 's/ main( contrib)?( non-free)?( non-free-firmware)?$/ main contrib non-free non-free-firmware/' /etc/apt/sources.list
fi
if [[ -f /etc/apt/sources.list.d/debian.sources ]]; then
  sudo sed -i -E 's/^Components:.*$/Components: main contrib non-free non-free-firmware/' /etc/apt/sources.list.d/debian.sources
fi

sudo apt-get update
apt_install_available \
  synaptic netselect-apt \
  git wget curl ca-certificates gnupg apt-transport-https lsb-release jq

DISTRO_CODENAME="$(. /etc/os-release && echo "${VERSION_CODENAME:-trixie}")"

if [[ "$SKIP_MIRROR" -eq 0 ]]; then
  if command -v netselect-apt >/dev/null 2>&1; then
    log "Benchmarking fastest Debian mirror ($DISTRO_CODENAME)..."
    TMP_MIRROR_DIR="$(mktemp -d)"
    COUNTRY_CODE="$(curl -fsSL --max-time 3 https://ipapi.co/country/ 2>/dev/null || true)"
    if [[ -n "$COUNTRY_CODE" ]] && (cd "$TMP_MIRROR_DIR" && sudo netselect-apt -n -c "$COUNTRY_CODE" "$DISTRO_CODENAME"); then
      :
    elif (cd "$TMP_MIRROR_DIR" && sudo netselect-apt -n "$DISTRO_CODENAME"); then
      :
    else
      warn "netselect-apt failed; keeping existing Debian sources."
    fi
    if [[ -s "$TMP_MIRROR_DIR/sources.list" ]]; then
      BEST_MIRROR_URL="$(awk '/^deb / {print $2; exit}' "$TMP_MIRROR_DIR/sources.list")"
      if [[ -n "$BEST_MIRROR_URL" ]]; then
        [[ -f /etc/apt/sources.list ]] && sudo cp -a /etc/apt/sources.list "/etc/apt/sources.list.bak.$(date +%Y%m%d%H%M%S)"
        sudo tee /etc/apt/sources.list >/dev/null <<EOF
deb ${BEST_MIRROR_URL} ${DISTRO_CODENAME} main contrib non-free non-free-firmware
deb ${BEST_MIRROR_URL} ${DISTRO_CODENAME}-updates main contrib non-free non-free-firmware
deb http://security.debian.org/debian-security ${DISTRO_CODENAME}-security main contrib non-free non-free-firmware
EOF
        ok "Updated /etc/apt/sources.list with ${BEST_MIRROR_URL} (+ updates & security)."
      fi
    fi
    rm -rf "$TMP_MIRROR_DIR"
  else
    warn "netselect-apt not available; keeping existing Debian sources."
  fi
fi

log "Updating and upgrading system packages..."
sudo apt-get update
sudo apt-get full-upgrade -y

# ==============================================================================
# 2. Wayfire Core Packages, GPU/Firmware, Audio, Portals & Dotfiles
# ==============================================================================
log "2/8: Installing Wayfire stack, Mesa/firmware, PipeWire, portals, and Dolphin..."

apt_install_available \
  wayfire wf-shell wcm \
  seatd \
  waybar foot kitty fuzzel rofi \
  xwayland x11-xserver-utils xdg-desktop-portal xdg-desktop-portal-wlr xdg-desktop-portal-gtk \
  pipewire wireplumber pipewire-pulse pipewire-alsa libspa-0.2-bluetooth pavucontrol \
  network-manager network-manager-gnome \
  wl-clipboard grim slurp \
  cava swaybg swaylock swayidle ddcutil wlr-randr mako-notifier ffmpeg \
  ibus ibus-wayland ibus-gtk3 ibus-gtk4 libglib2.0-bin dconf-cli libnotify-bin \
  thunar thunar-archive-plugin xarchiver gvfs gvfs-backends tumbler \
  unzip zip 7zip zstd xz-utils unrar-free \
  font-manager papirus-icon-theme librsvg2-common hicolor-icon-theme adwaita-icon-theme \
  gnome-system-monitor btop fastfetch lm-sensors qt6-wayland \
  mesa-vulkan-drivers libgl1-mesa-dri firmware-linux-nonfree \
  fonts-font-awesome fonts-noto-core fonts-noto-color-emoji fonts-lohit-beng-bengali fontconfig dbus-x11

# Polkit agent fallback
if apt-cache show lxpolkit >/dev/null 2>&1; then
  sudo apt-get install -y lxpolkit
elif apt-cache show policykit-1-gnome >/dev/null 2>&1; then
  sudo apt-get install -y policykit-1-gnome
elif apt-cache show polkit-kde-agent-1 >/dev/null 2>&1; then
  sudo apt-get install -y polkit-kde-agent-1
fi

log "Deploying Wayfire, Waybar, Rofi, GTK, and portal dotfiles..."
mkdir -p \
  "$HOME/.config/wayfire" \
  "$HOME/.config/waybar/scripts" \
  "$HOME/.config/fuzzel" \
  "$HOME/.config/kitty" \
  "$HOME/.config/fastfetch" \
  "$HOME/.local/bin" \
  "$HOME/.config/rofi/themes" \
  "$HOME/.config/gtk-3.0" \
  "$HOME/.config/gtk-4.0" \
  "$HOME/.config/xdg-desktop-portal" \
  "$HOME/.config/environment.d" \
  "$HOME/.config/Thunar" \
  "$HOME/.config/swaylock" \
  "$HOME/.config/mako" \
  "$HOME/.local/share/backgrounds"

cp -a "$DOTFILES_DIR/wayfire/wayfire.ini" "$HOME/.config/wayfire.ini"
cp -a "$DOTFILES_DIR/wayfire/dwindle.py" "$HOME/.config/wayfire/"
cp -a "$DOTFILES_DIR/wayfire/focus_dir.py" "$HOME/.config/wayfire/"
cp -a "$DOTFILES_DIR/wayfire/start_bg.sh" "$HOME/.config/wayfire/"
cp -a "$DOTFILES_DIR/wayfire/set_display.sh" "$HOME/.config/wayfire/"
cp -a "$DOTFILES_DIR/wayfire/wallpaper_picker.sh" "$HOME/.config/wayfire/"
cp -a "$DOTFILES_DIR/wayfire/update_lockscreen.sh" "$HOME/.config/wayfire/"
cp -a "$DOTFILES_DIR/waybar/." "$HOME/.config/waybar/"
cp -a "$DOTFILES_DIR/fuzzel/fuzzel.ini" "$HOME/.config/fuzzel/fuzzel.ini"
cp -a "$DOTFILES_DIR/kitty/." "$HOME/.config/kitty/"
cp -a "$DOTFILES_DIR/fastfetch/." "$HOME/.config/fastfetch/"
cp -a "$DOTFILES_DIR/fastfetch/fastfetch-random" "$HOME/.local/bin/fastfetch-random"
chmod +x "$HOME/.local/bin/fastfetch-random"
for rc in "$HOME/.bashrc" "$HOME/.zshrc"; do
  if [[ "$rc" == "$HOME/.bashrc" || -f "$rc" ]]; then
    touch "$rc"
    if ! grep -q 'fastfetch-random' "$rc"; then
      printf '\n# Auto-run random Fastfetch logo on interactive terminal start\n[[ $- == *i* ]] && [ -x "$HOME/.local/bin/fastfetch-random" ] && "$HOME/.local/bin/fastfetch-random" 2>/dev/null\n' >> "$rc"
    fi
  fi
done
cp -a "$DOTFILES_DIR/rofi/config.rasi" "$HOME/.config/rofi/config.rasi"
cp -a "$DOTFILES_DIR/rofi/themes/glass-vivid.rasi" "$HOME/.config/rofi/themes/glass-vivid.rasi"
cp -a "$DOTFILES_DIR/rofi/themes/app-grid.rasi" "$HOME/.config/rofi/themes/app-grid.rasi"
cp -a "$DOTFILES_DIR/rofi/themes/wallpaper-picker.rasi" "$HOME/.config/rofi/themes/wallpaper-picker.rasi"
cp -a "$DOTFILES_DIR/gtk-3.0/." "$HOME/.config/gtk-3.0/"
cp -a "$DOTFILES_DIR/gtk-4.0/." "$HOME/.config/gtk-4.0/"
cp -a "$DOTFILES_DIR/xdg-desktop-portal/." "$HOME/.config/xdg-desktop-portal/"
cp -a "$DOTFILES_DIR/environment.d/10-cursor.conf" "$HOME/.config/environment.d/10-cursor.conf"
cp -a "$DOTFILES_DIR/environment.d/20-ibus.conf" "$HOME/.config/environment.d/20-ibus.conf"
cp -a "$DOTFILES_DIR/Thunar/uca.xml" "$HOME/.config/Thunar/uca.xml"
cp -a "$DOTFILES_DIR/mako/config" "$HOME/.config/mako/config"
sed "s|@HOME@|$HOME|g" "$DOTFILES_DIR/swaylock/config" > "$HOME/.config/swaylock/config"
cp -a "$DOTFILES_DIR/scripts/toggle-bangla.sh" "$HOME/.local/bin/toggle-bangla.sh"
cp -a "$DOTFILES_DIR/scripts/install-bangla.sh" "$HOME/.local/bin/install-bangla.sh"
cp -a "$DOTFILES_DIR/scripts/install-swww.sh" "$HOME/.local/bin/install-swww.sh"
cp -a "$DOTFILES_DIR/scripts/fix-obs-mic.sh" "$HOME/.local/bin/fix-obs-mic.sh"
cp -a "$DOTFILES_DIR/wallpapers/default.png" "$HOME/.local/share/backgrounds/default.png"

chmod +x "$HOME/.config/wayfire/"*.sh "$HOME/.config/wayfire/"*.py "$HOME/.config/waybar/scripts/"* "$HOME/.local/bin/toggle-bangla.sh" "$HOME/.local/bin/install-bangla.sh" "$HOME/.local/bin/install-swww.sh" "$HOME/.local/bin/fix-obs-mic.sh" 2>/dev/null || true

# Pre-generate frosted-glass lockscreen image from default wallpaper
"$HOME/.config/wayfire/update_lockscreen.sh" "$HOME/.local/share/backgrounds/default.png" >/dev/null 2>&1 || true

# Install OpenBangla Keyboard 2.0.0 (Avro Phonetic / Probhat / National) for Debian 13
if ! dpkg -s openbangla-keyboard >/dev/null 2>&1; then
  log "Installing OpenBangla Keyboard 2.0.0..."
  TMP_OB="$(mktemp -d)"
  if curl -fsSL -o "$TMP_OB/openbangla.deb" "https://github.com/OpenBangla/OpenBangla-Keyboard/releases/download/2.0.0/OpenBangla-Keyboard_2.0.0-debian13.deb"; then
    sudo apt-get install -y "$TMP_OB/openbangla.deb" || warn "OpenBangla install failed; run ~/.local/bin/install-bangla.sh later."
  else
    warn "OpenBangla download failed; run ~/.local/bin/install-bangla.sh later."
  fi
  rm -rf "$TMP_OB"
fi

# Build swww v0.10.3 for smooth 60fps animated wallpaper transitions (compatible with Debian 13 rustc 1.85)
if ! command -v swww >/dev/null 2>&1 || ! command -v swww-daemon >/dev/null 2>&1; then
  log "Building swww v0.10.3 for smooth 60fps wallpaper transitions..."
  apt_install_available cargo rustc pkg-config liblz4-dev libwayland-dev wayland-protocols || true
  if command -v cargo >/dev/null 2>&1; then
    TMP_SWWW="$(mktemp -d)"
    if git clone --depth 1 --branch v0.10.3 https://github.com/LGFae/swww.git "$TMP_SWWW/swww" \
      && (cd "$TMP_SWWW/swww" && cargo build --release); then
      install -m 755 "$TMP_SWWW/swww/target/release/swww" "$HOME/.local/bin/swww"
      install -m 755 "$TMP_SWWW/swww/target/release/swww-daemon" "$HOME/.local/bin/swww-daemon"
      ok "Installed swww v0.10.3 to ~/.local/bin."
    else
      warn "swww build failed (falling back to swaybg); run ~/.local/bin/install-swww.sh later."
    fi
    rm -rf "$TMP_SWWW"
  fi
fi

# Apply XWayland root access immediately if running inside an active display session
if [[ -n "${DISPLAY:-}" ]] && command -v xhost >/dev/null 2>&1; then
  xhost +SI:localuser:root >/dev/null 2>&1 || true
fi

# Install JetBrainsMono Nerd Font for Kitty/Rofi icons if not already installed
if ! fc-list 2>/dev/null | grep -qi "JetBrainsMono Nerd Font"; then
  log "Installing JetBrainsMono Nerd Font..."
  mkdir -p "$HOME/.local/share/fonts/JetBrainsMonoNerdFont"
  TMP_NF="$(mktemp -d)"
  if curl -fsSL -o "$TMP_NF/JetBrainsMono.zip" "https://github.com/ryanoasis/nerd-fonts/releases/latest/download/JetBrainsMono.zip"; then
    unzip -oq "$TMP_NF/JetBrainsMono.zip" "*.ttf" -d "$HOME/.local/share/fonts/JetBrainsMonoNerdFont/" || true
    ok "Installed JetBrainsMono Nerd Font."
  else
    warn "JetBrainsMono Nerd Font download failed."
  fi
  rm -rf "$TMP_NF"
fi
command -v fc-cache >/dev/null 2>&1 && fc-cache -f >/dev/null 2>&1 || true

if command -v gsettings >/dev/null 2>&1; then
  gsettings set org.gnome.desktop.interface icon-theme 'Papirus-Dark' 2>/dev/null || true
  gsettings set org.gnome.desktop.interface color-scheme 'prefer-dark' 2>/dev/null || true
  gsettings set org.gnome.desktop.interface cursor-theme 'Adwaita' 2>/dev/null || true
  gsettings set org.gnome.desktop.interface cursor-size 24 2>/dev/null || true
  gsettings set org.freedesktop.ibus.general preload-engines "['xkb:us::eng', 'OpenBangla']" 2>/dev/null || true
  gsettings set org.freedesktop.ibus.general.hotkey triggers "['<Super>space']" 2>/dev/null || true
fi

# ==============================================================================
# 3. Permissions, TTY1 Auto-Start (No GDM/SDDM), & Global Wayland/Java Env
# ==============================================================================
log "3/8: Configuring hardware groups, seatd, NetworkManager, TTY1 launch, and /etc/environment..."

for grp in seat video render input; do
  if getent group "$grp" >/dev/null 2>&1; then
    sudo usermod -aG "$grp" "$USER"
  fi
done

for svc in seatd.service NetworkManager.service; do
  if unit_exists "$svc"; then
    sudo systemctl enable --now "$svc" 2>/dev/null || sudo systemctl enable "$svc" 2>/dev/null || true
  fi
done

IBUS_MARKER="# >>> wayfire-ibus-bangla >>>"
IBUS_BLOCK='
# >>> wayfire-ibus-bangla >>>
export GTK_IM_MODULE=ibus
export QT_IM_MODULE=ibus
export XMODIFIERS=@im=ibus
export GLFW_IM_MODULE=ibus
export SDL_IM_MODULE=ibus
# <<< wayfire-ibus-bangla <<<
'

TTY_MARKER="# >>> wayfire-tty1-autostart >>>"
TTY_BLOCK='
# >>> wayfire-tty1-autostart >>>
if [ -z "${WAYLAND_DISPLAY:-}" ] && [ "$(tty 2>/dev/null)" = "/dev/tty1" ]; then
  exec dbus-run-session wayfire
fi
# <<< wayfire-tty1-autostart <<<
'

for prof in "$HOME/.profile" "$HOME/.zprofile"; do
  if [[ "$prof" == "$HOME/.profile" || -f "$prof" ]]; then
    touch "$prof"
    if ! grep -qF "$IBUS_MARKER" "$prof"; then
      printf '%s\n' "$IBUS_BLOCK" >> "$prof"
      ok "Added IBus Bangla env exports to $prof"
    fi
    if ! grep -qF "$TTY_MARKER" "$prof"; then
      printf '%s\n' "$TTY_BLOCK" >> "$prof"
      ok "Added TTY1 auto-start to $prof"
    fi
  fi
done

# Global Wayland, IBus & Java XWayland fix (Burp Suite / Ghidra)
ensure_etc_env 'XDG_CURRENT_DESKTOP=Wayfire'
ensure_etc_env 'XDG_SESSION_TYPE=wayland'
ensure_etc_env 'MOZ_ENABLE_WAYLAND=1'
ensure_etc_env 'QT_QPA_PLATFORM=wayland;xcb'
ensure_etc_env '_JAVA_AWT_WM_NONREPARENTING=1'
ensure_etc_env 'GTK_IM_MODULE=ibus'
ensure_etc_env 'QT_IM_MODULE=ibus'
ensure_etc_env 'XMODIFIERS=@im=ibus'
ensure_etc_env 'GLFW_IM_MODULE=ibus'
ensure_etc_env 'SDL_IM_MODULE=ibus'
ok "Updated /etc/environment with Wayland + IBus + Java XWayland variables."

# ==============================================================================
# 4. Applications: Brave, Chrome, OBS Studio (+ PipeWire plugins), VLC, Discord,
#    Super Productivity, RustDesk, Antigravity CLI (agy), Antigravity IDE
# ==============================================================================
if [[ "$SKIP_APPS" -eq 0 ]]; then
  log "4/8: Installing browsers & desktop applications..."

  sudo install -d -m 0755 /usr/share/keyrings

  # Brave Browser
  if ! command -v brave-browser >/dev/null 2>&1; then
    log "Installing Brave Browser..."
    sudo curl -fsSLo /usr/share/keyrings/brave-browser-archive-keyring.gpg \
      https://brave-browser-apt-release.s3.brave.com/brave-browser-archive-keyring.gpg
    cat <<'EOF' | sudo tee /etc/apt/sources.list.d/brave-browser-release.sources >/dev/null
Types: deb
URIs: https://brave-browser-apt-release.s3.brave.com
Suites: stable
Components: main
Architectures: amd64
Signed-By: /usr/share/keyrings/brave-browser-archive-keyring.gpg
EOF
  fi

  # Google Chrome
  if ! command -v google-chrome >/dev/null 2>&1; then
    log "Installing Google Chrome..."
    curl -fsSL https://dl.google.com/linux/linux_signing_key.pub \
      | sudo gpg --dearmor --yes -o /usr/share/keyrings/google-chrome.gpg
    cat <<'EOF' | sudo tee /etc/apt/sources.list.d/google-chrome.sources >/dev/null
Types: deb
URIs: https://dl.google.com/linux/chrome-stable/deb/
Suites: stable
Components: main
Architectures: amd64
Signed-By: /usr/share/keyrings/google-chrome.gpg
EOF
  fi

  sudo apt-get update
  apt_install_available brave-browser google-chrome-stable obs-studio obs-plugins obs-pipewire-audio-capture vlc

  TMP_DEB_DIR="$(mktemp -d)"

  # Discord (.deb)
  if ! command -v discord >/dev/null 2>&1; then
    log "Installing Discord..."
    if curl -fsSL -o "$TMP_DEB_DIR/discord.deb" "https://discord.com/api/download?platform=linux&format=deb"; then
      sudo apt-get install -y "$TMP_DEB_DIR/discord.deb" || sudo apt-get -f install -y
    else
      warn "Discord download failed."
    fi
  fi

  # Super Productivity (direct latest .deb — avoids GitHub API rate limits)
  if ! command -v superproductivity >/dev/null 2>&1; then
    log "Installing Super Productivity..."
    SP_URL="https://github.com/johannesjo/super-productivity/releases/latest/download/superProductivity-amd64.deb"
    if curl -fsSL -o "$TMP_DEB_DIR/superproductivity.deb" "$SP_URL"; then
      sudo apt-get install -y "$TMP_DEB_DIR/superproductivity.deb" || sudo apt-get -f install -y
    else
      warn "Super Productivity .deb download failed."
    fi
  fi

  # RustDesk (resolve latest tag via redirect — avoids GitHub API rate limits)
  if ! command -v rustdesk >/dev/null 2>&1; then
    log "Installing RustDesk..."
    RD_TAG="$(curl -fsSLI -o /dev/null -w '%{url_effective}' https://github.com/rustdesk/rustdesk/releases/latest | awk -F/ '{print $NF}' || true)"
    RD_URL="https://github.com/rustdesk/rustdesk/releases/download/${RD_TAG}/rustdesk-${RD_TAG}-x86_64.deb"
    if [[ -n "$RD_TAG" ]] && curl -fsSL -o "$TMP_DEB_DIR/rustdesk.deb" "$RD_URL"; then
      sudo apt-get install -y "$TMP_DEB_DIR/rustdesk.deb" || sudo apt-get -f install -y
    else
      warn "RustDesk .deb download failed."
    fi
  fi

  rm -rf "$TMP_DEB_DIR"

  # Antigravity CLI (agy)
  if ! command -v agy >/dev/null 2>&1 && [[ ! -x "$HOME/.local/bin/agy" ]]; then
    log "Installing Antigravity CLI (agy)..."
    curl -fsSL https://antigravity.google/cli/install.sh | bash || warn "Antigravity CLI install failed — retry manually."
  fi

  # Antigravity IDE from Google
  if ! command -v antigravity >/dev/null 2>&1 && [[ ! -x /opt/antigravity/antigravity ]]; then
    log "Installing Google Antigravity IDE..."
    AGY_IDE_URL="https://opensnap.github.io/antigravity/install.sh"
    if ! curl -fsSL "$AGY_IDE_URL" | sudo -E env ANTIGRAVITY_LINUX_INSTALLER_URL="$AGY_IDE_URL" bash -s -- --all; then
      warn "Automated Antigravity IDE installer failed — download manually from https://antigravity.google/download"
    fi
  fi
else
  log "4/8: Skipping apps (--skip-apps)."
fi

# ==============================================================================
# 5. Docker, KVM/QEMU & Zero-Idle-RAM Daemons (systemd Socket Activation)
# ==============================================================================
if [[ "$SKIP_VIRT" -eq 0 ]]; then
  log "5/8: Installing Docker & KVM/QEMU and switching both to socket activation..."

  apt_install_available \
    docker.io docker-compose \
    qemu-system-x86 libvirt-daemon-system libvirt-clients virt-manager bridge-utils dnsmasq-base

  for grp in docker libvirt kvm; do
    if getent group "$grp" >/dev/null 2>&1; then
      sudo usermod -aG "$grp" "$USER"
    fi
  done
else
  log "5/8: Skipping Docker & KVM/QEMU install (--skip-virt)."
fi

if [[ "$SKIP_TUNING" -eq 0 ]]; then
  # Docker -> socket activation
  if unit_exists docker.service; then
    sudo systemctl disable --now docker.service containerd.service 2>/dev/null || true
    unit_exists docker.socket && sudo systemctl enable --now docker.socket 2>/dev/null || true
    ok "Docker switched to socket activation (0 MB idle)."
  fi

  # KVM / libvirt -> socket activation
  if unit_exists libvirtd.service; then
    sudo systemctl disable --now libvirtd.service 2>/dev/null || true
    for sock in libvirtd.socket libvirtd-ro.socket libvirtd-admin.socket; do
      unit_exists "$sock" && sudo systemctl enable --now "$sock" 2>/dev/null || true
    done
    ok "libvirtd switched to socket activation (0 MB idle)."
  fi

  # Disable unused AI & hardware services at boot
  for svc in ollama.service cups.service cups-browsed.service bluetooth.service ModemManager.service; do
    if unit_exists "$svc"; then
      sudo systemctl disable --now "$svc" 2>/dev/null || true
      ok "Disabled $svc"
    fi
  done

  # ============================================================================
  # 6. RAM Speed & zram Tuning
  # ============================================================================
  log "6/8: Tuning zram (zstd), zswap, sysctl cache bias, tmpfs /tmp, and psd..."

  apt_install_available systemd-zram-generator profile-sync-daemon os-prober

  sudo tee /etc/systemd/zram-generator.conf >/dev/null <<'EOF'
[zram0]
zram-size = ram / 2
compression-algorithm = zstd
swap-priority = 100
EOF

  # Disable zswap in GRUB (no zram conflict) and enable os-prober (Windows dual-boot entry)
  if [[ -f /etc/default/grub ]]; then
    GRUB_CHANGED=0
    if ! grep -q 'zswap.enabled=0' /etc/default/grub; then
      sudo cp -a /etc/default/grub "/etc/default/grub.bak.$(date +%Y%m%d%H%M%S)"
      sudo sed -i 's/^GRUB_CMDLINE_LINUX="\([^"]*\)"/GRUB_CMDLINE_LINUX="\1 zswap.enabled=0"/' /etc/default/grub
      sudo sed -i 's/GRUB_CMDLINE_LINUX=" /GRUB_CMDLINE_LINUX="/' /etc/default/grub
      GRUB_CHANGED=1
      ok "Appended zswap.enabled=0 to GRUB_CMDLINE_LINUX."
    fi
    if grep -q '^#*GRUB_DISABLE_OS_PROBER=' /etc/default/grub; then
      sudo sed -i 's/^#*GRUB_DISABLE_OS_PROBER=.*/GRUB_DISABLE_OS_PROBER=false/' /etc/default/grub
      GRUB_CHANGED=1
    else
      echo 'GRUB_DISABLE_OS_PROBER=false' | sudo tee -a /etc/default/grub >/dev/null
      GRUB_CHANGED=1
    fi
    if [[ "$GRUB_CHANGED" -eq 1 ]] && command -v update-grub >/dev/null 2>&1; then
      sudo update-grub
      ok "Updated GRUB (zswap.enabled=0 + Windows dual-boot os-prober enabled)."
    fi
  fi

  # Kernel cache bias & dirty-page tuning
  sudo tee /etc/sysctl.d/99-workstation-snappy.conf >/dev/null <<'EOF'
vm.swappiness = 100
vm.vfs_cache_pressure = 50
vm.dirty_background_ratio = 5
vm.dirty_ratio = 10
EOF
  sudo sysctl --system >/dev/null 2>&1 || true

  # Activate zram immediately if systemd is running
  if [[ -d /run/systemd/system ]]; then
    sudo systemctl daemon-reload
    sudo systemctl start systemd-zram-setup@zram0.service 2>/dev/null || true
  fi

  # Volatile /tmp in RAM (Debian 13 defaults /tmp to tmpfs; ensure unit enabled if present)
  if [[ ! -f /etc/systemd/system/tmp.mount && -f /usr/share/systemd/tmp.mount ]]; then
    sudo cp /usr/share/systemd/tmp.mount /etc/systemd/system/tmp.mount
  fi
  if unit_exists tmp.mount; then
    sudo systemctl enable tmp.mount 2>/dev/null || true
  fi

  # profile-sync-daemon (keep browser profiles in tmpfs)
  if command -v psd >/dev/null 2>&1; then
    [[ -f "$HOME/.config/psd/psd.conf" ]] || psd >/dev/null 2>&1 || true
    systemctl --user enable --now psd.service 2>/dev/null || systemctl --user enable psd.service 2>/dev/null || true
    ok "Initialized and enabled profile-sync-daemon (psd)."
  fi

  # ============================================================================
  # 7. Boot, Log & Workload Storage Caps + uv
  # ============================================================================
  log "7/8: Applying initramfs, journald, Docker log caps, and installing uv..."

  # Slim initrd.img
  if [[ -d /etc/initramfs-tools/conf.d ]]; then
    sudo tee /etc/initramfs-tools/conf.d/99-minimal.conf >/dev/null <<'EOF'
MODULES=dep
COMPRESS=zstd
EOF
    command -v update-initramfs >/dev/null 2>&1 && sudo update-initramfs -u
    ok "Updated initramfs with MODULES=dep and COMPRESS=zstd."
  fi

  # Cap journald
  sudo mkdir -p /etc/systemd/journald.conf.d
  sudo tee /etc/systemd/journald.conf.d/00-limits.conf >/dev/null <<'EOF'
[Journal]
SystemMaxUse=100M
SystemMaxFileSize=25M
RuntimeMaxUse=32M
EOF
  [[ -d /run/systemd/system ]] && sudo systemctl restart systemd-journald || true
  ok "Capped journald (100M disk / 25M file / 32M runtime)."

  # Cap Docker container logs (merge safely if daemon.json exists)
  sudo mkdir -p /etc/docker
  if [[ -s /etc/docker/daemon.json ]]; then
    TMP_DJ="$(mktemp)"
    jq '. + {"log-driver": "json-file", "log-opts": ((.["log-opts"] // {}) + {"max-size": "10m", "max-file": "3"})}' \
      /etc/docker/daemon.json > "$TMP_DJ"
    sudo mv "$TMP_DJ" /etc/docker/daemon.json
  else
    sudo tee /etc/docker/daemon.json >/dev/null <<'EOF'
{
  "log-driver": "json-file",
  "log-opts": {
    "max-size": "10m",
    "max-file": "3"
  }
}
EOF
  fi
  ok "Capped Docker logs in /etc/docker/daemon.json."

  # Install uv (shared-cache hardlinked Python wheels)
  if ! command -v uv >/dev/null 2>&1 && [[ ! -x "$HOME/.local/bin/uv" ]]; then
    curl -LsSf https://astral.sh/uv/install.sh | sh
    ok "Installed uv."
  fi

  # ============================================================================
  # 8. Automated 15-Day Maintenance Timer (systemd)
  # ============================================================================
  log "8/8: Installing 15-day automated maintenance systemd timer..."

  sudo tee /usr/local/sbin/workstation-maintenance.sh >/dev/null <<'EOF'
#!/usr/bin/env bash
set -euo pipefail
export DEBIAN_FRONTEND=noninteractive

apt-get update
apt-get full-upgrade -y
apt-get autopurge -y
apt-get clean

journalctl --vacuum-size=50M

if command -v docker >/dev/null 2>&1; then
  docker builder prune --keep-storage=5GB -f 2>/dev/null || true
  # Return Docker to 0 MB idle if socket-activated
  if systemctl is-enabled --quiet docker.socket 2>/dev/null; then
    systemctl stop docker.service containerd.service 2>/dev/null || true
  fi
fi
EOF
  sudo chmod 0755 /usr/local/sbin/workstation-maintenance.sh

  sudo tee /etc/systemd/system/workstation-maintenance.service >/dev/null <<'EOF'
[Unit]
Description=15-day workstation APT, journald, and Docker cache maintenance
After=network-online.target
Wants=network-online.target

[Service]
Type=oneshot
ExecStart=/usr/local/sbin/workstation-maintenance.sh
Nice=19
IOSchedulingClass=idle
EOF

  sudo tee /etc/systemd/system/workstation-maintenance.timer >/dev/null <<'EOF'
[Unit]
Description=Run workstation maintenance every 15 days

[Timer]
OnCalendar=*-*-1,16 04:00:00
RandomizedDelaySec=1h
Persistent=true

[Install]
WantedBy=timers.target
EOF

  if [[ -d /run/systemd/system ]]; then
    sudo systemctl daemon-reload
    sudo systemctl enable --now workstation-maintenance.timer
  else
    sudo ln -sf /etc/systemd/system/workstation-maintenance.timer \
      /etc/systemd/system/timers.target.wants/workstation-maintenance.timer 2>/dev/null || true
  fi
  ok "Scheduled workstation-maintenance.timer (1st & 16th of every month, Persistent=true)."
else
  log "6-8/8: Skipping system tuning & maintenance timer (--skip-tuning)."
fi

log "Bootstrap complete!"
cat <<'EOF'
Next steps:
  1. Reboot so seat/video/render/input/docker/libvirt/kvm groups, zram, zswap.enabled=0, and /etc/environment take effect.
  2. Log in on TTY1 — Wayfire launches automatically via dbus-run-session.
  3. Verify after reboot:
       free -m && zramctl && findmnt /tmp
       systemctl list-timers workstation-maintenance.timer
       ps aux | grep -E "dockerd|libvirtd"
EOF
