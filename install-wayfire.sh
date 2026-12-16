#!/usr/bin/env bash
set -euo pipefail

DOTFILES_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

echo "Installing Wayfire + Waybar + Rofi stack for Ubuntu 26.04..."
sudo apt update
sudo apt install -y \
  wayfire wf-shell wcm \
  waybar rofi kitty cava swaybg ddcutil \
  xwayland x11-xserver-utils xdg-desktop-portal-wlr xdg-desktop-portal-gtk \
  grim slurp wl-clipboard mako-notifier lxpolkit \
  pavucontrol network-manager-gnome fonts-font-awesome

mkdir -p ~/.config/wayfire ~/.config/waybar/scripts ~/.config/rofi/themes \
         ~/.config/gtk-3.0 ~/.config/gtk-4.0 ~/.config/xdg-desktop-portal \
         ~/.config/environment.d

cp -a "$DOTFILES_DIR/wayfire/wayfire.ini" ~/.config/wayfire.ini
cp -a "$DOTFILES_DIR/wayfire/dwindle.py" ~/.config/wayfire/
cp -a "$DOTFILES_DIR/wayfire/start_bg.sh" ~/.config/wayfire/
cp -a "$DOTFILES_DIR/wayfire/wallpaper_picker.sh" ~/.config/wayfire/
cp -a "$DOTFILES_DIR/waybar/." ~/.config/waybar/
cp -a "$DOTFILES_DIR/rofi/config.rasi" ~/.config/rofi/config.rasi
cp -a "$DOTFILES_DIR/rofi/themes/glass-vivid.rasi" ~/.config/rofi/themes/glass-vivid.rasi
cp -a "$DOTFILES_DIR/gtk-3.0/." ~/.config/gtk-3.0/
cp -a "$DOTFILES_DIR/gtk-4.0/." ~/.config/gtk-4.0/
cp -a "$DOTFILES_DIR/xdg-desktop-portal/." ~/.config/xdg-desktop-portal/
cp -a "$DOTFILES_DIR/environment.d/10-cursor.conf" ~/.config/environment.d/10-cursor.conf

chmod +x ~/.config/wayfire/*.sh ~/.config/wayfire/*.py ~/.config/waybar/scripts/*

gsettings set org.gnome.desktop.interface cursor-theme 'Yaru'
gsettings set org.gnome.desktop.interface cursor-size 24

echo "Done! Log out and select 'Wayfire' at the login screen."
