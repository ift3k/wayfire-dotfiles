#!/usr/bin/env bash
# ==============================================================================
# Debian / Parrot OS / Ubuntu -> Wayfire Complete Bootstrap & Tuning Script
# Repo: https://github.com/ift3k/wayfire-dotfiles
#
# Usage (fresh install):
#   git clone https://github.com/ift3k/wayfire-dotfiles.git ~/wayfire-dotfiles
#   cd ~/wayfire-dotfiles && ./bootstrap.sh
#
# Or directly via curl:
#   curl -fsSL https://raw.githubusercontent.com/ift3k/wayfire-dotfiles/main/bootstrap.sh | bash
#
# Optional flags:
#   --skip-mirror   Skip mirror speed benchmarking / sources rewrite
#   --skip-apps     Skip third-party GUI apps (Brave, Chrome, Discord, etc.)
#   --skip-tuning   Skip systemd socket activation, zram, sysctl, initramfs caps
# ==============================================================================
set -euo pipefail

REPO_URL="https://github.com/ift3k/wayfire-dotfiles.git"
SKIP_MIRROR=0
SKIP_APPS=0
SKIP_TUNING=0

for arg in "$@"; do
  case "$arg" in
    --skip-mirror) SKIP_MIRROR=1 ;;
    --skip-apps)   SKIP_APPS=1 ;;
    --skip-tuning) SKIP_TUNING=1 ;;
    -h|--help)
      sed -n '2,18p' "$0"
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

if [[ "${EUID:-$(id -u)}" -eq 0 ]]; then
  echo "Run this script as your normal user (with sudo), not as root." >&2
  exit 1
fi

# Refresh sudo upfront
sudo -v

# If piped via curl | bash, clone repo first and re-exec from local clone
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
  exec bash "$HOME/wayfire-dotfiles/bootstrap.sh" "$@"
fi

DOTFILES_DIR="$SCRIPT_DIR"
export DEBIAN_FRONTEND=noninteractive

# Helper: install only packages that exist in current APT repos
apt_install_available() {
  local to_install=()
  local pkg
  for pkg in "$@"; do
    if apt-cache show "$pkg" >/dev/null 2>&1; then
      to_install+=("$pkg")
    else
      warn "Package not in APT repos (skipping): $pkg"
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

# ==============================================================================
# 1. APT, Synaptic & Fastest Mirror Selection
# ==============================================================================
log "1/7: Setting up APT tools, Synaptic, and fastest mirror..."

sudo apt-get update
apt_install_available \
  synaptic netselect-apt \
  git wget curl ca-certificates gnupg apt-transport-https lsb-release jq

DISTRO_ID="$(. /etc/os-release && echo "${ID:-debian}")"
DISTRO_CODENAME="$(. /etc/os-release && echo "${VERSION_CODENAME:-bookworm}")"

if [[ "$SKIP_MIRROR" -eq 0 ]]; then
  case "$DISTRO_ID" in
    parrot)
      log "Parrot OS detected — benchmarking Parrot mirrors..."
      PARROT_MIRRORS=(
        "https://deb.parrot.sh/parrot"
        "https://ftp.halifax.rwth-aachen.de/parrotsec"
        "https://mirrors.ocf.berkeley.edu/parrot"
        "https://mirror.0xem.ma/parrot"
        "https://mirror.amberit.com.bd/parrotsec"
        "https://mirrors.tuna.tsinghua.edu.cn/parrot"
        "https://free.nchc.org.tw/parrot"
      )
      PARROT_SUITE="${DISTRO_CODENAME:-lory}"
      BEST_MIRROR=""
      BEST_TIME="999"
      for m in "${PARROT_MIRRORS[@]}"; do
        t="$(curl -fsSL -o /dev/null --max-time 4 -w '%{time_total}' "${m}/dists/${PARROT_SUITE}/Release" 2>/dev/null || echo "999")"
        if awk -v a="$t" -v b="$BEST_TIME" 'BEGIN{exit !(a < b)}'; then
          BEST_TIME="$t"
          BEST_MIRROR="$m"
        fi
      done
      if [[ -n "$BEST_MIRROR" && "$BEST_TIME" != "999" ]]; then
        ok "Fastest Parrot mirror: $BEST_MIRROR (${BEST_TIME}s)"
        if [[ -f /etc/apt/sources.list.d/parrot.list ]]; then
          sudo cp -a /etc/apt/sources.list.d/parrot.list "/etc/apt/sources.list.d/parrot.list.bak.$(date +%Y%m%d%H%M%S)"
          sudo sed -i -E "s|https?://[^/]+/parrot(sec)?|${BEST_MIRROR}|g" /etc/apt/sources.list.d/parrot.list
        fi
      else
        warn "Mirror benchmark failed; keeping existing Parrot sources."
      fi
      ;;
    debian)
      if command -v netselect-apt >/dev/null 2>&1; then
        log "Debian detected — running netselect-apt for fastest mirror..."
        TMP_MIRROR_DIR="$(mktemp -d)"
        if (cd "$TMP_MIRROR_DIR" && sudo netselect-apt -n -c "$(curl -s --max-time 3 https://ipapi.co/country/ 2>/dev/null || echo '')" "$DISTRO_CODENAME" 2>/dev/null || sudo netselect-apt -n "$DISTRO_CODENAME"); then
          if [[ -s "$TMP_MIRROR_DIR/sources.list" ]]; then
            [[ -f /etc/apt/sources.list ]] && sudo cp -a /etc/apt/sources.list "/etc/apt/sources.list.bak.$(date +%Y%m%d%H%M%S)"
            sudo cp "$TMP_MIRROR_DIR/sources.list" /etc/apt/sources.list
            ok "Updated /etc/apt/sources.list with fastest Debian mirror."
          fi
        else
          warn "netselect-apt failed; keeping current Debian sources."
        fi
        rm -rf "$TMP_MIRROR_DIR"
      fi
      ;;
    ubuntu)
      log "Ubuntu detected — keeping system mirror (or configure via Software & Updates)."
      ;;
    *)
      warn "Unrecognized distro ($DISTRO_ID) — keeping existing APT sources."
      ;;
  esac
fi

log "Updating and upgrading system packages..."
sudo apt-get update
sudo apt-get full-upgrade -y

# ==============================================================================
# 2. Wayfire Core Packages & Desktop Customization Stack
# ==============================================================================
log "2/7: Installing Wayfire core packages, audio, networking, and portals..."

apt_install_available \
  wayfire wf-shell wcm \
  seatd \
  waybar foot kitty fuzzel rofi \
  xwayland xdg-desktop-portal-wlr xdg-desktop-portal-gtk \
  pipewire wireplumber pipewire-pulse pipewire-alsa pavucontrol \
  network-manager network-manager-gnome \
  wl-clipboard grim slurp \
  cava swaybg ddcutil mako-notifier \
  dolphin breeze-icon-theme qt6ct \
  fonts-font-awesome dbus-x11

# Polkit agent fallback across Debian/Parrot/Ubuntu
if apt-cache show policykit-1-gnome >/dev/null 2>&1; then
  sudo apt-get install -y policykit-1-gnome
elif apt-cache show polkit-kde-agent-1 >/dev/null 2>&1; then
  sudo apt-get install -y polkit-kde-agent-1
elif apt-cache show lxpolkit >/dev/null 2>&1; then
  sudo apt-get install -y lxpolkit
fi

log "Deploying Wayfire, Waybar, Rofi, GTK, and portal dotfiles..."
mkdir -p \
  "$HOME/.config/wayfire" \
  "$HOME/.config/waybar/scripts" \
  "$HOME/.config/rofi/themes" \
  "$HOME/.config/gtk-3.0" \
  "$HOME/.config/gtk-4.0" \
  "$HOME/.config/xdg-desktop-portal" \
  "$HOME/.config/environment.d"

cp -a "$DOTFILES_DIR/wayfire/wayfire.ini" "$HOME/.config/wayfire.ini"
cp -a "$DOTFILES_DIR/wayfire/dwindle.py" "$HOME/.config/wayfire/"
cp -a "$DOTFILES_DIR/wayfire/start_bg.sh" "$HOME/.config/wayfire/"
cp -a "$DOTFILES_DIR/wayfire/wallpaper_picker.sh" "$HOME/.config/wayfire/"
cp -a "$DOTFILES_DIR/waybar/." "$HOME/.config/waybar/"
cp -a "$DOTFILES_DIR/rofi/config.rasi" "$HOME/.config/rofi/config.rasi"
cp -a "$DOTFILES_DIR/rofi/themes/glass-vivid.rasi" "$HOME/.config/rofi/themes/glass-vivid.rasi"
cp -a "$DOTFILES_DIR/gtk-3.0/." "$HOME/.config/gtk-3.0/"
cp -a "$DOTFILES_DIR/gtk-4.0/." "$HOME/.config/gtk-4.0/"
cp -a "$DOTFILES_DIR/xdg-desktop-portal/." "$HOME/.config/xdg-desktop-portal/"
cp -a "$DOTFILES_DIR/environment.d/10-cursor.conf" "$HOME/.config/environment.d/10-cursor.conf"

chmod +x "$HOME/.config/wayfire/"*.sh "$HOME/.config/wayfire/"*.py "$HOME/.config/waybar/scripts/"* 2>/dev/null || true

if command -v gsettings >/dev/null 2>&1; then
  gsettings set org.gnome.desktop.interface cursor-theme 'Yaru' 2>/dev/null || true
  gsettings set org.gnome.desktop.interface cursor-size 24 2>/dev/null || true
fi

# ==============================================================================
# 3. Permissions, TTY1 Auto-Start (No GDM/SDDM), & Java XWayland Fix
# ==============================================================================
log "3/7: Configuring seatd, user groups, TTY1 Wayfire launch, and Java XWayland fix..."

sudo usermod -aG seat,video "$USER"
if unit_exists seatd.service; then
  sudo systemctl enable --now seatd.service
fi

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
    if ! grep -qF "$TTY_MARKER" "$prof"; then
      printf '%s\n' "$TTY_BLOCK" >> "$prof"
      ok "Added TTY1 auto-start to $prof"
    fi
  fi
done

# Java XWayland fix for Burp Suite & Ghidra
if ! grep -q '^_JAVA_AWT_WM_NONREPARENTING=1$' /etc/environment 2>/dev/null; then
  echo '_JAVA_AWT_WM_NONREPARENTING=1' | sudo tee -a /etc/environment >/dev/null
  ok "Added _JAVA_AWT_WM_NONREPARENTING=1 to /etc/environment"
fi

# ==============================================================================
# 4. Applications: Brave, Chrome, Discord, Super Productivity, RustDesk,
#    Antigravity CLI (agy), Antigravity IDE
# ==============================================================================
if [[ "$SKIP_APPS" -eq 0 ]]; then
  log "4/7: Installing browsers & desktop applications..."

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
  apt_install_available brave-browser google-chrome-stable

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
  log "4/7: Skipping apps (--skip-apps)."
fi

# ==============================================================================
# 5. Zero-Idle-RAM Daemons (systemd Socket Activation)
# ==============================================================================
if [[ "$SKIP_TUNING" -eq 0 ]]; then
  log "5/7: Configuring zero-idle-RAM daemons (socket activation)..."

  # Docker -> socket activation
  if unit_exists docker.service; then
    sudo systemctl disable --now docker.service containerd.service 2>/dev/null || true
    unit_exists docker.socket && sudo systemctl enable --now docker.socket
    ok "Docker switched to socket activation (0 MB idle)."
  fi

  # KVM / libvirt -> socket activation
  if unit_exists libvirtd.service; then
    sudo systemctl disable --now libvirtd.service 2>/dev/null || true
    for sock in libvirtd.socket libvirtd-ro.socket; do
      unit_exists "$sock" && sudo systemctl enable --now "$sock"
    done
    ok "libvirtd switched to socket activation."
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
  log "6/7: Tuning zram, zswap, sysctl cache bias, tmpfs /tmp, and psd..."

  apt_install_available systemd-zram-generator profile-sync-daemon

  sudo tee /etc/systemd/zram-generator.conf >/dev/null <<'EOF'
[zram0]
zram-size = ram / 2
compression-algorithm = zstd
EOF

  # Disable zswap in GRUB so it does not compete with zram
  if [[ -f /etc/default/grub ]]; then
    if ! grep -q 'zswap.enabled=0' /etc/default/grub; then
      sudo cp -a /etc/default/grub "/etc/default/grub.bak.$(date +%Y%m%d%H%M%S)"
      sudo sed -i 's/^GRUB_CMDLINE_LINUX="\([^"]*\)"/GRUB_CMDLINE_LINUX="\1 zswap.enabled=0"/' /etc/default/grub
      sudo sed -i 's/GRUB_CMDLINE_LINUX=" /GRUB_CMDLINE_LINUX="/' /etc/default/grub
      command -v update-grub >/dev/null 2>&1 && sudo update-grub
      ok "Appended zswap.enabled=0 to GRUB_CMDLINE_LINUX"
    fi
  fi

  # Kernel cache bias
  sudo tee /etc/sysctl.d/99-snappy.conf >/dev/null <<'EOF'
vm.swappiness=100
vm.vfs_cache_pressure=50
EOF
  sudo sysctl --system >/dev/null

  # Volatile /tmp in RAM
  if [[ ! -f /etc/systemd/system/tmp.mount && -f /usr/share/systemd/tmp.mount ]]; then
    sudo cp /usr/share/systemd/tmp.mount /etc/systemd/system/tmp.mount
  fi
  if unit_exists tmp.mount; then
    sudo systemctl enable tmp.mount 2>/dev/null || true
    ok "Enabled tmp.mount (active on reboot)."
  fi

  # profile-sync-daemon (keep browser profiles in tmpfs)
  if command -v psd >/dev/null 2>&1; then
    systemctl --user enable psd.service 2>/dev/null || true
    ok "Enabled profile-sync-daemon (psd) user service."
  fi

  # ============================================================================
  # 7. Boot, Log & Workload Storage Caps + uv
  # ============================================================================
  log "7/7: Applying initramfs, journald, Docker log caps, and installing uv..."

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
RuntimeMaxUse=32M
EOF
  sudo systemctl restart systemd-journald
  ok "Capped journald (100M disk / 32M runtime)."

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
else
  log "5-7/7: Skipping system tuning (--skip-tuning)."
fi

log "Bootstrap complete!"
cat <<'EOF'
Next steps:
  1. Reboot so seat/video groups, zram, zswap.enabled=0, tmp.mount, and _JAVA_AWT_WM_NONREPARENTING=1 take effect.
  2. If a display manager (lightdm/gdm3/sddm) is installed and you want pure TTY1 auto-start, disable it:
       sudo systemctl disable lightdm gdm3 sddm 2>/dev/null || true
  3. Log in on TTY1 — Wayfire launches automatically via dbus-run-session.
EOF
