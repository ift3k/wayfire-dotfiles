#!/usr/bin/env bash
set -euo pipefail

DEB_URL="https://github.com/OpenBangla/OpenBangla-Keyboard/releases/download/2.0.0/OpenBangla-Keyboard_2.0.0-debian13.deb"
DEB_PATH="/tmp/openbangla.deb"

echo "[1/4] Downloading OpenBangla Keyboard 2.0.0 for Debian 13 (if needed)..."
if [[ ! -s "${DEB_PATH}" ]]; then
  curl -fSL -o "${DEB_PATH}" "${DEB_URL}"
fi

echo "[2/4] Installing IBus, Wayland/GTK frontends, and OpenBangla Keyboard..."
sudo apt-get update
sudo apt-get install -y \
  ibus \
  ibus-wayland \
  ibus-gtk3 \
  ibus-gtk4 \
  libglib2.0-bin \
  dconf-cli \
  libnotify-bin \
  fonts-lohit-beng-bengali \
  "${DEB_PATH}"

echo "[3/4] Configuring /etc/environment and IBus defaults..."
ensure_etc_env() {
  local line="$1"
  local key="${line%%=*}"
  sudo touch /etc/environment
  if grep -q "^${key}=" /etc/environment 2>/dev/null; then
    sudo sed -i "s|^${key}=.*|${line}|" /etc/environment
  else
    echo "${line}" | sudo tee -a /etc/environment >/dev/null
  fi
}

ensure_etc_env "GTK_IM_MODULE=ibus"
ensure_etc_env "QT_IM_MODULE=ibus"
ensure_etc_env "XMODIFIERS=@im=ibus"
ensure_etc_env "GLFW_IM_MODULE=ibus"
ensure_etc_env "SDL_IM_MODULE=ibus"

if command -v im-config >/dev/null 2>&1; then
  im-config -n ibus || true
fi

export GTK_IM_MODULE=ibus
export QT_IM_MODULE=ibus
export XMODIFIERS=@im=ibus
export GLFW_IM_MODULE=ibus
export SDL_IM_MODULE=ibus

echo "[4/4] Starting IBus and registering OpenBangla + English (US)..."
ibus-daemon -drx
sleep 1

if command -v gsettings >/dev/null 2>&1; then
  gsettings set org.freedesktop.ibus.general preload-engines "['xkb:us::eng', 'OpenBangla']" || true
  gsettings set org.freedesktop.ibus.general.hotkey triggers "['<Super>space']" || true
fi

ibus engine "xkb:us::eng" || true

echo "Done! Press Super+Space to toggle between English (US) and বাংলা (OpenBangla)."
echo "Right-click the OpenBangla panel/open openbangla-keyboard to switch between Avro Phonetic, Probhat, National (Jatiya), Munir, or Bornona."
echo "Note: Log out and log back in once so all already-running apps (Brave, Kitty, Thunar) pick up the IBus environment variables."
