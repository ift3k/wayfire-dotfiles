<div align="center">

# ✨ Wayfire Glass & Vivid Dotfiles (Ubuntu 26.04)

[![Ubuntu](https://img.shields.io/badge/Ubuntu-26.04%20LTS-E95420?style=for-the-badge&logo=ubuntu&logoColor=white)](https://ubuntu.com/)
[![Wayfire](https://img.shields.io/badge/Wayfire-0.10.0-38BDF8?style=for-the-badge&logo=wayland&logoColor=white)](https://github.com/wayfirewm/wayfire)
[![Waybar](https://img.shields.io/badge/Waybar-0.15.0-4ADE80?style=for-the-badge)](https://github.com/Alexays/Waybar)
[![Rofi](https://img.shields.io/badge/Rofi-2.0.0-C084FC?style=for-the-badge)](https://github.com/davatorium/rofi)

**A frosted-glass, vivid, Hyprland-inspired Wayfire desktop for Ubuntu 26.04 — featuring dynamic W/H Dwindle BSP tiling, focus-follows-mouse, slim cyan active borders, live rainbow CAVA audio visualizer, 1-second network speedmeter, DDC/CI brightness, and a glassy Rofi launcher.**

</div>

---

## ⚡ One-Command Fresh Install Bootstrap (Debian)

Run directly on a fresh Debian install:

```bash
curl -fsSL https://raw.githubusercontent.com/ift3k/wayfire-dotfiles/main/bootstrap.sh | bash
```

Or clone and run:

```bash
git clone https://github.com/ift3k/wayfire-dotfiles.git ~/wayfire-dotfiles
cd ~/wayfire-dotfiles && ./bootstrap.sh
```

**What `bootstrap.sh` automates:**
1. **APT, Synaptic & Fastest Mirror:** Installs `synaptic` + `netselect-apt`, benchmarks nearest Debian mirror (`main contrib non-free non-free-firmware`), updates & upgrades.
2. **Wayfire Core & Dotfiles:** Installs `wayfire`, `seatd`, `waybar`, `foot`, `kitty`, `fuzzel`, `rofi`, `xwayland`, `xdg-desktop-portal-wlr`, `pipewire`, `wireplumber`, `network-manager`, `wl-clipboard`, `grim`, `slurp`, `dolphin`, and deploys all dotfiles.
3. **Permissions, TTY1 Auto-Start & Java Fix:** Adds user to `seat,video`, enables `seatd`, sets TTY1 `exec dbus-run-session wayfire` in `~/.profile` (no GDM/SDDM), adds `_JAVA_AWT_WM_NONREPARENTING=1` to `/etc/environment` for Burp Suite & Ghidra.
4. **Apps:** Installs `git`, `wget`, `brave-browser`, `google-chrome-stable`, `dolphin`, `kitty`, `discord`, `superproductivity`, `rustdesk`, Antigravity CLI (`agy`), and Google Antigravity IDE.
5. **Zero-Idle-RAM Daemons:** Switches `docker` and `libvirtd` to systemd socket activation; disables `ollama`, `cups`, `bluetooth`, and `ModemManager`.
6. **RAM Speed & zram:** Configures `systemd-zram-generator` (`ram / 2`, `zstd`), appends `zswap.enabled=0` to GRUB, applies `vm.swappiness=100` & `vm.vfs_cache_pressure=50`, enables `tmp.mount` and `profile-sync-daemon` (`psd`).
7. **Storage Caps & `uv`:** Sets minimal `zstd` initramfs (`MODULES=dep`), caps `journald` (100M/32M), caps Docker logs (`10m` x 3), and installs `uv`.

Optional flags: `--skip-mirror`, `--skip-apps`, `--skip-tuning`.

---

## 🧭 Architecture Overview

```mermaid
flowchart LR
    WF["Wayfire 0.10.0<br/>(blur, decoration, ipc-rules, vswitch 6x1)"] -->|"IPC Socket"| DW["dwindle.py<br/>Dynamic W/H BSP Tiler<br/>+ Focus-Follows-Mouse"]
    WF -->|"autostart"| BG["start_bg.sh -> swaybg<br/>Instant Wallpaper"]
    WF -->|"autostart"| WB["Waybar 0.15.0<br/>(Transparent Glass Pills)"]
    WB --> WS["wayfire_ws.py + switch_ws.py<br/>6 Vivid Clickable Workspaces"]
    WB --> CAVA["cava_waybar.py<br/>Slim 5-Color Visualizer"]
    WB --> NET["net_speed.py<br/>1s Upload/Download"]
    WB --> AUD["PulseAudio + audio_menu.sh<br/>Speaker / Headphone Switcher"]
    WB --> BRI["brightness.sh (ddcutil)<br/>Monitor DDC/CI Control"]
    WB --> PWR["power_menu.sh<br/>Rofi Power Menu"]
```

---

## 📦 Dependencies

### Core Compositor & Shell
| Package | Purpose |
| :--- | :--- |
| `wayfire` (`0.10.0-1`) | 3D Wayland compositor with Kawase blur & IPC |
| `wf-shell`, `wcm` | Wayfire config manager GUI & fallback shell |
| `waybar` (`0.15.0-1`) | Transparent glass top bar |
| `rofi` (`2.0.0`) | Glassy app launcher, wallpaper picker, audio/power menus |
| `swaybg` | Instant (<10ms) Wayland wallpaper daemon |
| `kitty` | Default terminal emulator |

### Audio, Brightness, Portals & Utilities
| Package | Purpose |
| :--- | :--- |
| `cava` (`0.10.7`) | Real-time audio spectrum visualizer in Waybar |
| `pavucontrol`, `pipewire` / `wireplumber` | Volume mixer + Speaker (`Line Out`) / Headphone port switching |
| `ddcutil` | Hardware monitor brightness control over DDC/CI |
| `network-manager-gnome` | `nm-connection-editor` GUI from Waybar speedmeter |
| `xwayland` | X11 app compatibility |
| `xdg-desktop-portal-wlr`, `xdg-desktop-portal-gtk` | ScreenCast/Screenshot & GTK file dialogs without 25s GNOME timeout |
| `grim`, `slurp`, `wl-clipboard` | Screenshots & Wayland clipboard |
| `mako-notifier`, `policykit-1-gnome` | Notifications & Polkit auth agent |
| `fonts-font-awesome` | Waybar & Rofi icon glyphs |

---

## 🚀 Full Installation Process (Ubuntu 26.04)

### 1. Clone & Run Installer
```bash
git clone https://github.com/ift3k/wayfire-dotfiles.git ~/wayfire-dotfiles
cd ~/wayfire-dotfiles
chmod +x install-wayfire.sh
./install-wayfire.sh
```

### 2. Manual Installation (Step-by-Step)
1. **Install packages:**
   ```bash
   sudo apt update && sudo apt install -y wayfire wf-shell wcm waybar rofi kitty cava swaybg ddcutil xwayland xdg-desktop-portal-wlr xdg-desktop-portal-gtk grim slurp wl-clipboard mako-notifier policykit-1-gnome pavucontrol network-manager-gnome fonts-font-awesome
   ```
2. **Deploy configs:**
   - `wayfire/wayfire.ini` -> `~/.config/wayfire.ini`
   - `wayfire/{dwindle.py,start_bg.sh,wallpaper_picker.sh}` -> `~/.config/wayfire/`
   - `waybar/*` -> `~/.config/waybar/`
   - `rofi/config.rasi` & `rofi/themes/glass-vivid.rasi` -> `~/.config/rofi/`
   - `gtk-3.0/*` & `gtk-4.0/*` -> `~/.config/gtk-3.0/` & `~/.config/gtk-4.0/`
   - `xdg-desktop-portal/*` -> `~/.config/xdg-desktop-portal/`
   - `environment.d/10-cursor.conf` -> `~/.config/environment.d/10-cursor.conf`
3. **Sync cursor theme:**
   ```bash
   gsettings set org.gnome.desktop.interface cursor-theme 'Yaru'
   gsettings set org.gnome.desktop.interface cursor-size 24
   ```
4. **Log in:** Log out of GNOME, click the gear icon at the GDM login screen, and select **Wayfire**.

---

## ⌨️ Keybindings

| Shortcut | Action |
| :--- | :--- |
| `Super + Enter` | Open terminal (`kitty`) |
| `Super + s` | Open glassy `rofi` app launcher |
| `Super + b` | Open Brave Browser (`brave-browser`) |
| `Super + e` | Open File Manager (`nautilus`, translucent + glassy) |
| `Super + i` | Open Ubuntu System Settings (`gnome-control-center`) |
| `Super + Shift + w` | Open `rofi` thumbnail wallpaper picker (persists + runs `wallust` if installed) |
| `Super + q` / `Alt + F4` | Close active window |
| `Super + 1..6` | Switch to workspace `1`–`6` |
| `Super + Shift + 1..6` | Move active window to workspace `1`–`6` |
| `Super + Shift + e` | Workspace grid overview (`expo`) |
| `Super + Left-Drag` / `Right-Drag` | Move / Resize window |
| `Print` / `Shift + Print` | Fullscreen / Region screenshot (`grim` + `slurp`) |

---

## 🎨 Visual & Behavioral Features

### 1. Dynamic W/H Dwindle Tiling (`wayfire/dwindle.py`)
- Uses Wayfire `ipc-rules` (`window-rules/events/watch` + `window-rules/configure-view`).
- Splits are **not permanent**: every node dynamically splits **side-by-side** when `W >= H` and **top-and-bottom** when `H > W`, recomputing automatically when windows open or close.
- Includes **focus-follows-mouse** (`80ms` cursor polling via `window-rules/get_cursor_position` + `focus-view`).

### 2. Transparent Glassy Waybar (`waybar/`)
- **Left:**
  - **Workspaces 1–6** (`wayfire_ws.py` + `switch_ws.py`): 6 vivid colors (`#38bdf8`, `#4ade80`, `#facc15`, `#f472b6`, `#a78bfa`, `#fb7185`), **clickable** and event-driven.
  - **CAVA Visualizer** (`cava_waybar.py`): slim 8px bars with `#2ECC71`, `#E67E22`, `#E74C3C`, `#3498DB`, `#9B59B6`, auto-hides after `1.5s` of silence.
- **Center:** Purple clock pill (`#c084fc`).
- **Right Only:**
  - **1s Speedmeter** (`net_speed.py`): live download (`#22d3ee`) / upload (`#4ade80`); click opens `nm-connection-editor`.
  - **Volume & Output Switcher** (`pulseaudio` + `audio_menu.sh`): left-click opens `pavucontrol`, right-click opens `rofi` Speaker (`Line Out`) / Headphone switcher, middle-click mutes.
  - **Monitor Brightness** (`brightness.sh`): `ddcutil` DDC/CI; scroll `±5%`, click opens `rofi` preset menu.
  - **Power Button** (`power_menu.sh`): `#fb7185` icon opening `rofi` Lock / Logout / Suspend / Reboot / Shutdown.

### 3. Glassy Rofi & GTK Window Controls
- `rofi/themes/glass-vivid.rasi`: translucent dark glass (`rgba(14, 16, 28, 0.56)`), `#38bdf8` cyan outer border, borderless glassy-white selected highlight (`rgba(255, 255, 255, 0.22)`), backed by Wayfire Kawase blur.
- `gtk-3.0/gtk.css` & `gtk-4.0/gtk.css`: vivid colored window control buttons (`−` yellow `#facc15`, `□` green `#4ade80`, `×` coral `#fb7185`).
- `wayfire.ini` `[decoration]`: `forced_views = all`, `title_height = 0`, `border_size = 2`, `active_color = 0.22 0.74 0.97 1.0` (`#38bdf8` cyan border on focused windows).

---

## 🛠️ Troubleshooting Notes Baked Into These Configs

- **25s slow app launch (`nautilus`, `brave-browser`, `wf-background`):** Ubuntu's default `xdg-desktop-portal` hangs waiting for `org.freedesktop.impl.portal.desktop.gnome`. Fixed via `xdg-desktop-portal/wayfire-portals.conf` + `portals.conf` + `swaybg` instead of GTK `wf-background`.
- **Active window border color in Wayfire 0.10:** `[decoration]` requires `forced_views = all` (to override CSD apps) and float RGBA (`0.22 0.74 0.97 1.0`).
- **Consistent cursor size in GTK4 vs Wayfire:** `environment.d/10-cursor.conf`, `gtk-3.0/settings.ini`, `gtk-4.0/settings.ini`, and `wayfire.ini` all pin `Yaru` at native `24px`.
