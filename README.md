<div align="center">

# ✨ Wayfire Glass & Vivid Dotfiles (Debian 13 / Debian-Based)

[![Debian](https://img.shields.io/badge/Debian-13%20Trixie-A81D33?style=for-the-badge&logo=debian&logoColor=white)](https://www.debian.org/)
[![Wayfire](https://img.shields.io/badge/Wayfire-0.9%2B-38BDF8?style=for-the-badge&logo=wayland&logoColor=white)](https://github.com/wayfirewm/wayfire)
[![Waybar](https://img.shields.io/badge/Waybar-Glass-4ADE80?style=for-the-badge)](https://github.com/Alexays/Waybar)
[![swww](https://img.shields.io/badge/swww-60fps%20Wallpapers-C084FC?style=for-the-badge)](https://github.com/LGFae/swww)

**A frosted-glass, vivid, Hyprland-inspired Wayfire desktop for Debian 13 (Trixie) & Debian-based distros — installable straight from a minimal CLI netinst with one command.**

</div>

---

## ⚡ Fresh Debian CLI Bootstrap (One Command)

Run directly from a fresh **Debian netinst CLI** — works logged in as **either `root` or your normal user** (auto-installs `sudo`, adds your user to the `sudo` group, and re-execs cleanly without logging out):

```bash
wget -qO- https://raw.githubusercontent.com/ift3k/wayfire-dotfiles/main/bootstrap.sh | bash
```

Or with `curl`:

```bash
curl -fsSL https://raw.githubusercontent.com/ift3k/wayfire-dotfiles/main/bootstrap.sh | bash
```

Or clone and run locally:

```bash
git clone https://github.com/ift3k/wayfire-dotfiles.git ~/wayfire-dotfiles
cd ~/wayfire-dotfiles && ./bootstrap.sh
```

Then **reboot** (or log in on `tty1`): Wayfire launches automatically via `~/.profile` (`exec dbus-run-session wayfire`) with no heavy display manager (no GDM/SDDM).

Optional flags: `--skip-mirror`, `--skip-apps`, `--skip-virt`, `--skip-tuning`.

---

## 🔧 What `bootstrap.sh` Automates

1. **Bloat Locks, APT, Synaptic & Fastest Mirror:** Configures `99norecommends` (`Install-Recommends/Suggests "false"`) + `01_nodoc`, enables `main contrib non-free non-free-firmware`, installs `synaptic` + `netselect-apt`, benchmarks the nearest Debian mirror, updates & upgrades.
2. **Wayfire Core, Desktop UX & Dotfiles:**
   - Installs `wayfire`, `wf-shell`, `wcm`, `seatd`, `waybar`, `kitty`, `fuzzel`, `rofi`, `xwayland`, `x11-xserver-utils`, `xdg-desktop-portal` + `-wlr` + `-gtk`, `pipewire`, `wireplumber`, `network-manager`, `wl-clipboard`, `grim`, `slurp`, `cava`, `swaybg`, `swaylock`, `swayidle`, `ddcutil`, `wlr-randr`, `mako-notifier`, `ffmpeg`, `thunar` (+ `thunar-archive-plugin`, `xarchiver`, `7zip`, `unzip`, `zstd`), `font-manager`, `papirus-icon-theme`, `gnome-system-monitor`, `btop`, `fastfetch`, `lm-sensors`, `mesa-vulkan-drivers`, `firmware-linux-nonfree`, `fonts-noto-core`, `fonts-noto-color-emoji`, `fonts-lohit-beng-bengali`, and `JetBrainsMono Nerd Font`.
   - Installs **IBus + OpenBangla Keyboard 2.0.0** (`Avro Phonetic`, `Probhat`, `National/Jatiya`, `Munir`, `Bornona`) with `Super + Space` English ↔ বাংলা switching.
   - Builds **`swww v0.10.3`** into `~/.local/bin/` (compatible with Debian 13 `rustc 1.85.1`) for true 60fps animated wallpaper transitions.
   - Deploys all configs: `wayfire.ini`, `dwindle.py`, `focus_dir.py`, `start_bg.sh`, `wallpaper_picker.sh`, `update_lockscreen.sh`, `waybar/`, `fuzzel/`, `kitty/`, `rofi/` (`glass-vivid`, `app-grid`, `wallpaper-picker`), `swaylock/`, `mako/`, `Thunar/uca.xml`, `gtk-3.0/`, `gtk-4.0/`, `xdg-desktop-portal/`, `environment.d/`, and `~/.local/bin/{toggle-bangla.sh,install-bangla.sh,install-swww.sh}`.
3. **Permissions, TTY1 Auto-Start & Global Env:** Adds user to `seat,video,render,input`, enables `seatd` & `NetworkManager`, configures TTY1 Wayfire autostart + IBus env vars in `~/.profile` and `/etc/environment`, and sets `_JAVA_AWT_WM_NONREPARENTING=1` for Burp Suite & Ghidra.
4. **Apps:** Installs `brave-browser`, `google-chrome-stable`, `obs-studio` (+ `obs-plugins` for Wayland PipeWire Screen Capture + `obs-pipewire-audio-capture`), `vlc`, `discord`, `superproductivity`, `rustdesk`, Antigravity CLI (`agy`), and Google Antigravity IDE.
5. **Docker, KVM/QEMU & Zero-Idle-RAM Daemons:** Installs Docker & libvirt/QEMU with systemd socket activation (0 MB idle); disables `ollama`, `cups`, `bluetooth`, and `ModemManager`.
6. **RAM Speed & zram:** Configures `systemd-zram-generator` (`ram / 2`, `zstd`), `tmp.mount`, `profile-sync-daemon`, and tuned `sysctl` VM settings.
7. **Storage Caps & `uv`:** Minimal `zstd` initramfs, `journald` & Docker log caps, and `uv`.
8. **15-Day Automated Maintenance (`workstation-maintenance.timer`):** Bi-monthly `apt full-upgrade`, journal vacuum, and Docker builder prune.

---

## ⌨️ Complete Shortcuts Reference

### Launching & Apps
| Shortcut | Action |
| :--- | :--- |
| `Super + Enter` | Open terminal (`kitty` with random Fastfetch art) |
| `Super + S` | Open **Fuzzel** fast search launcher (Up/Down wraps top ↔ bottom) |
| `Super + A` | Open **Rofi A–Z App Grid** (6×4 icon overview, all 4 arrows + click/Enter) |
| `Super + B` | Open Brave Browser |
| `Super + E` | Open File Manager (**Thunar**, frosted glass; Right-click → *Open Terminal Here* opens Kitty) |
| `Super + I` | Open Wayfire Config Manager (`wcm`) |
| `Ctrl + Shift + Esc` | Open System Monitor (`gnome-system-monitor`) |

### Window Management & Tiling
| Shortcut | Action |
| :--- | :--- |
| `Super + Q` / `Alt + F4` | Close active window |
| `Super + Shift + Left/Right/Up/Down` | Switch focus between tiled windows by direction (wraps around edges) |
| `Super + Right-Drag` | **Resize** any window freely from anywhere inside it (stays resized!) |
| `Super + Left-Drag` | **Move** any window freely from anywhere inside it |
| `Super + U` | **Re-tile** current workspace back into a clean 50/50 Dwindle layout |
| `Super + Tab` | Window spread on current workspace (`scale`) |
| `Alt + Tab` / `Alt + Shift + Tab` | Cycle windows |
| `Super` (tap) / `Super + Shift + E` | Workspace grid overview (`expo`) |

### Workspaces
| Shortcut | Action |
| :--- | :--- |
| `Super + 1..6` | Switch to workspace `1`–`6` *(shows subtle top-center toast if already on that workspace)* |
| `Super + Shift + 1..6` | Move active window to workspace `1`–`6` |
| `Ctrl + Super + Left/Right` | Previous / Next workspace |
| `Ctrl + Super + Shift + Left/Right` | Move active window to Previous / Next workspace |

### Wallpapers, Lock, Input & System
| Shortcut | Action |
| :--- | :--- |
| `Super + W` | Open **Big Thumbnail Wallpaper Gallery** (4×2 240px cards, 60fps `swww` `grow` transition + auto-updates lockscreen) |
| `Super + L` | Lock screen (**frosted-glass blurred wallpaper** via `swaylock`) |
| `Super + Space` | Toggle keyboard **English (US) ↔ বাংলা (OpenBangla)** with notification |
| `Super + Shift + R` | Display refresh rate picker (`100 / 80 / 60 / 50 Hz`) |
| `Super + Esc` | Power menu (Lock / Logout / Suspend / Reboot / Shutdown) |
| `Print` / `Shift + Print` | Fullscreen / Region screenshot (`grim` + `slurp`) |

---

## 📖 Feature Manual & Customization

### 1. Dynamic Dwindle Tiling + Free Mouse Resize (`wayfire/dwindle.py`)
- New windows automatically tile in a Hyprland-style W/H spiral (`W >= H` splits side-by-side, `H > W` splits top-and-bottom) with `6px` gaps and `6px` cyan active borders (`wayfire.ini` `[decoration]`).
- **Resize freedom:** After initial tiling, drag any window edge (including Kitty!) or hold `Super + Right-Drag` to resize freely. `dwindle.py` tracks each workspace's window set and will **not** snap your resized windows back when focusing or switching workspaces.
- Press **`Super + U`** anytime to re-snap the current workspace back to 50/50 Dwindle (`SIGUSR1`).

### 2. Wallpaper Gallery & 60fps Transitions (`wayfire/wallpaper_picker.sh`, `swww`)
- Drop `.png`, `.jpg`, `.jpeg`, or `.webp` wallpapers into either:
  - `~/.local/share/backgrounds/`
  - `~/Pictures/Wallpaper/`
- Press **`Super + W`** — thumbnails (`480×270`) are cached in `~/.cache/wallpaper-thumbs/` for instant opening.
- Picking a wallpaper transitions smoothly at 60fps via `swww` (`--transition-type grow --transition-duration 1.5`) and regenerates the blurred lockscreen (`~/.cache/lockscreen.png`) in the background.
- If `swww` wasn't built during bootstrap, run `~/.local/bin/install-swww.sh` anytime.

### 3. Frosted-Glass Lock Screen (`swaylock/config`, `wayfire/update_lockscreen.sh`)
- Pressing **`Super + L`** (or sleep via `swayidle`) locks with a blurred, dimmed copy of your active wallpaper (`~/.cache/lockscreen.png`) and a translucent cyan/Catppuccin indicator ring (`JetBrainsMono Nerd Font`, Caps Lock indicator, failed attempt counter).

### 4. Bangla Typing (`OpenBangla Keyboard` + `IBus`)
- Press **`Super + Space`** to switch between **English (US)** (`xkb:us::eng`) and **বাংলা** (`OpenBangla`).
- To switch OpenBangla layout (**Avro Phonetic**, **Probhat**, **National/Jatiya**, **Munir**, **Bornona**), launch `OpenBangla Keyboard` from `Super + S` / `Super + A` or run `/usr/share/openbangla-keyboard/openbangla-gui`.
- Standalone installer: `~/.local/bin/install-bangla.sh`.

### 5. Workspace Toast & Glassy Notifications (`mako/config`, `waybar/scripts/switch_ws.py`)
- Pressing `Super + N` while already on workspace `N` shows a subtle translucent top-center toast (`Workspace N — Already on workspace N`) that auto-dismisses after 1.4s without stacking.

### 6. OBS Studio on Wayland, Audio Duplex & XWayland Root Apps
- `bootstrap.sh` explicitly installs `obs-studio`, `obs-plugins` (`linux-pipewire.so` — required for **Screen Capture (PipeWire)** when `99norecommends` is enabled), `obs-pipewire-audio-capture`, and `vlc`.
- If PipeWire ever resets your onboard audio card to output-only (disabling your headset mic in OBS), run `~/.local/bin/fix-obs-mic.sh` to restore **Analog Stereo Duplex** + **Front Microphone** at 100%.
- `wayfire.ini` autoboots `lxpolkit` and runs `xhost +SI:localuser:root` on login so `sudo synaptic` and `synaptic-pkexec` open cleanly on Wayland.
- `Thunar/uca.xml` binds **Open Terminal Here** directly to `kitty --working-directory %f`.

---

## 🔄 Updating an Existing Machine After `git pull`

```bash
cd ~/tools/desktop/wayfire-dotfiles
git pull --ff-only
./bootstrap.sh --skip-mirror --skip-apps --skip-virt --skip-tuning
```
