#!/usr/bin/env bash
set -euo pipefail

echo "[1/3] Installing Rust & Wayland build dependencies for swww v0.10.3..."
sudo apt-get update
sudo apt-get install -y cargo rustc pkg-config liblz4-dev libwayland-dev wayland-protocols

echo "[2/3] Cloning and building swww v0.10.3 (compatible with Debian 13 rustc 1.85.1)..."
TMP_DIR="$(mktemp -d)"
trap 'rm -rf "$TMP_DIR"' EXIT
git clone --depth 1 --branch v0.10.3 https://github.com/LGFae/swww.git "$TMP_DIR/swww"
(
  cd "$TMP_DIR/swww"
  cargo build --release
)

echo "[3/3] Installing swww & swww-daemon to ~/.local/bin and starting daemon..."
mkdir -p "$HOME/.local/bin"
install -m 755 "$TMP_DIR/swww/target/release/swww" "$HOME/.local/bin/swww"
install -m 755 "$TMP_DIR/swww/target/release/swww-daemon" "$HOME/.local/bin/swww-daemon"

pkill -x wf-background 2>/dev/null || true
pkill -x swaybg 2>/dev/null || true
pkill -x swww-daemon 2>/dev/null || true
setsid -f "$HOME/.local/bin/swww-daemon" </dev/null >/dev/null 2>&1
sleep 0.5

IMG="$HOME/.local/share/backgrounds/default.png"
if [[ -f "$HOME/.cache/current_wallpaper" ]]; then
  CAND="$(cat "$HOME/.cache/current_wallpaper")"
  [[ -f "$CAND" ]] && IMG="$CAND"
fi
"$HOME/.local/bin/swww" img "$IMG" --transition-type grow --transition-pos center --transition-duration 1.2 --transition-fps 60

echo "Done! Press Super+W to enjoy smooth 60fps animated wallpaper transitions."
