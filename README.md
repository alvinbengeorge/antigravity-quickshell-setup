# ✦ Antigravity Quickshell Desktop Setup

A high-performance, modern desktop shell built with **[Quickshell](https://quickshell.org/)** (QtQuick/QML) and tailored specifically for **Hyprland** on Wayland. Designed for pairing with **Google Antigravity** workflows, featuring dynamic reactive theming, real-time audio visualization, hardware telemetry, and fluid macOS-inspired micro-interactions.

> [!NOTE]
> **Platform Support**: This configuration is designed and tested natively on **Fedora Linux** (Rawhide / Fedora 40+), but is **fully configurable for Arch Linux** and other modern Wayland distributions with minimal package adjustments.

---

## ✦ Key Features

- **✦ Antigravity Dynamic Island**:
  - Live AI agent trajectory tracking and active status indicator.
  - **4-Band Real-Time Audio Visualizer**: Symmetrical live FFT equalizer (Sub-bass, Bass, Mid, Treble) with audio-reactive bass pulse aura.
  - **Dynamic Album Art Theming**: Extracts dominant vibrant accents from track artwork on the fly and adapts island borders, glows, and dropdown mini-player.
  - One-click access to the Antigravity HUD, media player, and omnibar.
- **⚡ Native Rust Multi-Call Engine (`agy-tools`)**:
  - Sub-millisecond procfs CPU, RAM, and network telemetry (**22x speedup**).
  - Hardware-accelerated SIMD real-to-complex FFT audio visualizer (**10x less RAM**, near-zero CPU).
  - High-speed Wayland clipboard caching with thumbnail previews (**7x speedup**).
  - Multi-threaded Docker container & image management (**3.4x speedup**).
  - **Zero-config dual dispatch:** Runs native Rust if compiled, with seamless automatic fallback to bundled Python scripts.
- **⚡ Lite Mode (`Super + Shift + L`)**:
  - Instantly toggles between full visual effects and a lightweight zero-overhead mode for gaming and heavy workloads.
  - Shuts down background audio-stream monitoring daemons (`audio_beat_tracker.py`), freezes complex QML canvas animations, and suppresses album art extraction.
- **🎨 Synchronized Compositor & App Theming**:
  - **Hyprland Active Window Borders & Glow**: Automatically computes 45° border gradients and soft drop-shadow colors directly in Hyprland's Lua compositor engine in real time.
  - **Terminal (`kitty`)**: Generates ANSI palettes and Starship prompt colors on the fly, reloading active terminals with `SIGUSR1`.
  - **GTK & Browser Theming**: Updates GNOME `color-scheme` to `prefer-dark` and syncs GTK 3/4 `settings.ini`, `~/.gtkrc-2.0`, and Flatpak overrides.
  - **Lock Screen (`hyprlock`)**: Synchronizes lock screen colors and wallpaper automatically.
- **🔋 Tri-State Battery Pill**:
  - Click the battery pill in the TopBar to cycle between:
    1. **Percentage** (e.g. `85%`)
    2. **Time Remaining** (e.g. `4h 12min`)
    3. **Live Power Draw** (e.g. `14.2W` discharging or `+28.5W` fast charging)
  - Right-click opens GNOME Power Statistics.
- **📺 Hardware Shaders (`hyprshade`)**:
  - Curated GLSL 300 ES shaders ready to toggle:
    - **CRT Mode**: Curved barrel distortion, phosphor bloom, 600-line scanlines, and subtle chromatic aberration.
    - **Night Light**: Warm eye-care color temperature (~3200K).
    - **Vibrance**: Saturation and dynamic range boost.
    - **Grayscale**: High-contrast monochromatic black & white.
- **🎛 Control Center, File Manager & Overlays**:
  - **Native QML + Rust File Manager (`Super + E`)**: Left-side slide-in drawer (`bin/file_manager` in `agy-tools`) with List/Grid switch, bookmarks, live filter, inline QuickLook side-by-side preview (images, code/text, folders), safe trash/rename/mkdir/copy/cut/paste, **Set as Wallpaper**, **Open in Kitty**, and **full Git telemetry** (branch, ahead/behind, repo-wide & per-file `+added/-deleted` diff line counts, staged/modified/untracked badges, last commit, and inline `git diff` viewer).
  - **Quick Shell / Quake Drawer (`Super + Shift + \`` / `ipc call quake toggle`)**: Slide-down terminal overlay with persistent `cwd` (supports chained `cd && ...`), command history, exit code & duration pill, copy/clear/cancel, and Hyprland blur.
  - **GNOME-Style Capture & Screen Record Toolbar (`PrintScreen`)**: Floating 2-tier card with **Selection / Window / Screen / OCR**, **Screenshot / Record (`wf-recorder`) / OCR** switcher, delay (`0s/3s/5s`), audio (`Mute/Sys/Mic`), circular shutter/stop button, TopBar `REC` timer pill, and post-capture toast with **`swappy`** / `satty` annotation edit.
  - **Live Hyprland Layout & Compositor Tuner (`Super + Shift + T`)**: Right-side floating inspector with live mini-desktop preview, 4 presets (`Clean`, `Bento`, `Sharp`, `Dreamy`), sliders for gaps/rounding/border/opacity/blur/shadow, Revert, and persistent Save to `~/.config/hypr/antigravity-tuner.lua`.
  - **In-Shell Wallhaven Browser**: Live SFW 1080p+ search, sort (`Top/Hot/Latest/Random`), category filters, pagination, and 1-click download & apply straight into `~/Pictures/Wallpapers`.
  - **Depth Clock**: 3-layer wallpaper sandwich (**Wallpaper → 12H/24H Editorial Clock → Cached Subject Cutout**) powered by **`rembg` (`isnet-general-use`)** in an isolated Python 3.12 `uv` venv (`~/.local/share/quickshell/depth-venv`), with instant fallback silhouette matte and zero idle CPU.
  - **Dynamic System-Wide Theming (GTK3/4, Qt5/6, Spotifast, Hyprlock)**: `agy-tools apply_system_theme` syncs libadwaita `gtk.css`, `qt6ct`/`qt5ct` (`breeze-dark`) & Kvantum palettes, optional **Spotifast** themes (`spotifast reload-themes`), and **From Art** / **Art WP** media-art theme & wallpaper overrides (taking priority over Gradient mode).
  - **System Monitor (`Super + Shift + M`)**: Curved-arc monitor with live graphs for **CPU**, **RAM**, **SWAP**, **NET**, and **`GPU0`** (Intel/AMD frequency & utilization), plus `/proc` process inspector.
  - **Native Rust Microsoft Teams Client**: Replaces WhatsApp/OpenWA with a `teams_client` Rust backend, `TeamsPill`, and `TeamsPanel` featuring CDP token renewal and threaded chat replies.
  - **Shortcut-Only Radial Pie Menu (`Super + G`)**: 9-slice quick wheel focused strictly on keyboard-shortcut panels (`DISPLAY`, `TASKS`, `WORKFLOWS`, `CLIPBOARD`, `SHORTCUTS`, `WINDOWS`, `SHELL`, `WALLPAPER`, `TUNER`).
  - **Control Center (Slide-in from Right)**: Connectivity, audio/brightness sliders, power profiles, theme/font/surface switchers, and grouped/collapsible notifications with mute & actions.
- **🎨 4 Surface Modes & Material 3 Expressive**:
  - Switch live between **Flat**, **Plastic**, **Glass** (Snell refraction + dispersion + adaptive light-backdrop contrast), and **Material** (M3 tonal container ladder + Pixel scalloped `MaterialShape` silhouettes in clock, timer, toggles, and headers).
- **🖥 Interactive Desktop Widgets & Shaders**:
  - Right-click the desktop to toggle **Clock & Calendar**, **Antigravity Quota**, **Pull Requests**, **Jira Issues**, **Daily Habits**, **Hacker News**, **Focus Timer** (with Auto-DND sync & Top Bar countdown chip), and **Audio Visualizer**, plus **Lock Widgets**, **3D Parallax**, **Atmosphere FX** (`aurora`, `rain`, `motes`), and magnetic snap alignment guides.
  - **Wallpaper & Theme Studio (`Super + W`)**: 8 dedicated carousel floors (**Wallpapers**, **Themes**, **Shaders**, **Styles**, **Fonts**, **FX**, **Auto Switch**) including the **Liquid Ink** domain-warped GLSL transition shader.
  - **Theme-Aware Bottom Audio Edge Glow**: Full-width click-through GLSL ribbon (`audio_edge_glow.frag.qsb`) powered by 32-band Rust FFT that flows strictly along the bottom edge and matches your active theme.
  - **CPU / Temp / `GPU0` Pill Toggle**: Click or scroll the CPU metric in `SystemPill` to cycle between `CPU %`, `TMP °C`, and `GPU0 %` (right-click opens System Monitor).
  - **DNF Updates Pill (`DnfPill`)**: Live Fedora update counter in the Top Bar.

---

## 📦 Installation & Dependencies

### 1. Fedora Linux (Native)

> [!IMPORTANT]
> **Fedora COPR Repository**: `quickshell` is not part of the standard Fedora base repositories. You must enable the **`lionheartp/Hyprland`** COPR repository, which provides packaged and tested builds of Quickshell and Hyprland for Fedora 40+:
> ```bash
> sudo dnf copr enable lionheartp/Hyprland
> ```

Install compositor, shell, media, and telemetry packages via `dnf`:

```bash
# 1. Enable Quickshell & Hyprland COPR repository
sudo dnf copr enable -y lionheartp/Hyprland

# 2. Core Compositor & Shell
sudo dnf install -y quickshell hyprland kitty

# 3. Audio, Media, Wayland Clipboard & Utilities
sudo dnf install -y playerctl grim slurp upower cliphist wl-clipboard \
                    pipewire-utils pulseaudio-utils libnotify \
                    gsettings-desktop-schemas

# 4. System & D-Bus Libraries
sudo dnf install -y python3-dbus

# 5. Install hyprshade for GLSL Screen Shaders
pip3 install --user hyprshade
```

### 2. Arch Linux (Adaptation)

All packages are readily available in Arch's official repositories and the AUR:

```bash
# Core Compositor & Utilities
sudo pacman -S hyprland kitty playerctl grim slurp upower \
               pipewire-pulse python-dbus libnotify

# AUR Packages (Quickshell & Hyprshade)
yay -S quickshell-git hyprshade
```

### 3. ⚡ High-Performance Native Rust Engine (`agy-tools`)

The shell includes a consolidated multi-call native Rust engine (`agy-tools`) delivering up to **22x faster execution** and **10x lower memory overhead** for hardware telemetry, live audio FFT spectrum tracking, clipboard caching, and container management.

```bash
# Automated 1-step build (auto-installs Rust toolchain via rustup if missing):
./scripts/build_rust.sh
```

> [!TIP]
> **Graceful Zero-Configuration Fallback**: If Rust is not built yet, all desktop services seamlessly and automatically fall back to the bundled Python scripts with zero manual configuration. Building Rust is optional, but strongly recommended for minimum latency and near-zero CPU usage.

> [!TIP]
> **Arch Configuration Notes**:
> - Ensure your PipeWire user services are active (`systemctl --user enable --now pipewire pipewire-pulse wireplumber`).
> - The audio visualizer automatically detects the default PipeWire audio monitor (`@DEFAULT_MONITOR@`) or EasyEffects sink.
> - If your laptop battery sysfs node is named `BAT1` instead of `BAT0`, the battery service automatically falls back cleanly to UPower's `DisplayDevice` over D-Bus.

---

## 🚀 Setup & Deployment

### Quick Start (Automated 1-Step Installer)

The easiest way to set up the entire desktop shell, verify dependencies, link configurations, and compile the native Rust engine is via the automated installer:

```bash
# Clone the repository
git clone https://github.com/alvinbengeorge/antigravity-quickshell-setup.git ~/custom_quickshell
cd ~/custom_quickshell

# Run the 1-step installer
./install.sh
```

> [!TIP]
> **Non-Interactive Mode**: Pass `./install.sh -y` to automatically accept all defaults and launch the shell upon completion.

---

### Manual Setup (Step-by-Step)

#### Step 1: Clone & Symlink Quickshell Configuration

Clone this repository and symlink it to your user's Quickshell configuration path under the target name `antigravity`:

```bash
# Clone repository
git clone https://github.com/alvinbengeorge/antigravity-quickshell-setup.git ~/custom_quickshell

# Create config directory and symlink
mkdir -p ~/.config/quickshell
ln -s ~/custom_quickshell ~/.config/quickshell/antigravity
```

### Step 2: Configure Hyprland

This repository includes the complete, production-tested Hyprland setup under [`hypr/`](hypr/) (including Lua config, standard `.conf`, lock screen configs, shaders, and helper scripts).

You can either copy the bundled setup directly:
```bash
# Optional: Copy the bundled complete Hyprland setup
cp -r ~/custom_quickshell/hypr/* ~/.config/hypr/
```

Or add the autostart entry, layer rules, and keybinds to your existing config:

#### If using `hyprland.lua`:
```lua
-- Autostart Quickshell Antigravity configuration
hl.exec_cmd("qs -c antigravity")

-- Smooth blur for Quickshell panels and overlays
hl.layerrule({
    rule = "blur",
    match = { namespace = "quickshell:(launcher|session|antigravity:hud|clipboard|wallpapertheme|docker|runner|windowswitcher|whatsapp|systemmonitor|controlcenter|osd|omnibar|notifications)" }
})
hl.layerrule({
    rule = "ignorealpha 0.2",
    match = { namespace = "quickshell:(launcher|session|antigravity:hud|clipboard|wallpapertheme|docker|runner|windowswitcher|whatsapp|systemmonitor|controlcenter|osd|omnibar|notifications)" }
})

-- Recommended Keybindings
local mod = "SUPER"
hl.bind(mod .. " + Space", hl.dsp.exec_cmd("qs -c antigravity ipc call search toggle"))
hl.bind(mod .. " + A",     hl.dsp.exec_cmd("qs -c antigravity ipc call antigravity toggle"))
hl.bind(mod .. " + V",     hl.dsp.exec_cmd("qs -c antigravity ipc call clipboard toggle"))
hl.bind(mod .. " + Tab",   hl.dsp.exec_cmd("qs -c antigravity ipc call windowSwitcher toggle"))
hl.bind(mod .. " + Escape",hl.dsp.exec_cmd("qs -c antigravity ipc call session toggle"))
hl.bind(mod .. " + SHIFT + L", hl.dsp.exec_cmd("qs -c antigravity ipc call liteMode toggle"))
hl.bind(mod .. " + SHIFT + M", hl.dsp.exec_cmd("qs -c antigravity ipc call systemMonitor toggle"))
```

#### If using `hyprland.conf`:
```ini
# Autostart
exec-once = qs -c antigravity

# Layer Shell Blur Rules
layerrule = blur, quickshell:(launcher|session|antigravity:hud|clipboard|wallpapertheme|docker|runner|windowswitcher|whatsapp|systemmonitor|controlcenter|osd|omnibar|notifications)
layerrule = ignorealpha 0.2, quickshell:(launcher|session|antigravity:hud|clipboard|wallpapertheme|docker|runner|windowswitcher|whatsapp|systemmonitor|controlcenter|osd|omnibar|notifications)

# Keybindings
$mainMod = SUPER
bind = $mainMod, Space, exec, qs -c antigravity ipc call search toggle
bind = $mainMod, A,     exec, qs -c antigravity ipc call antigravity toggle
bind = $mainMod, V,     exec, qs -c antigravity ipc call clipboard toggle
bind = $mainMod, Tab,   exec, qs -c antigravity ipc call windowSwitcher toggle
bind = $mainMod, Escape,exec, qs -c antigravity ipc call session toggle
bind = $mainMod SHIFT, L, exec, qs -c antigravity ipc call liteMode toggle
bind = $mainMod SHIFT, M, exec, qs -c antigravity ipc call systemMonitor toggle
```

### Step 3: Test and Launch

Run Quickshell in test mode or launch it directly in the background:

```bash
# Launch active shell configuration
qs -c antigravity

# Or check live shell logs in real time
quickshell log -c antigravity -t 30
```

---

## ⌨️ Hyprland Keybindings Reference

| Shortcut | Action | Description |
|---|---|---|
| `Super + Space` / `Super + K` | **Spotlight Omnibar & App Suite** | Universal application search, math, currencies, color inspector, glyphs & semantic commands |
| `Super + A` / `Super + I` | **Antigravity AI HUD** | Access agent instructions, active trajectories & brain logs |
| `Super + V` | **Clipboard History** | Visual clipboard manager with search and image preview |
| `Super + Tab` | **Window Switcher** | Alt-Tab style visual switcher across workspaces |
| `Super + Escape` / `Super + X` | **Session Menu** | Lock, Logout, Suspend, Reboot, or Shutdown dialog |
| `Super + E` | **File Manager Drawer** | Native QML + Rust left-side explorer with List/Grid switch, QuickLook preview & full Git diff telemetry |
| `Super + G` | **Radial Pie Menu** | 9-slice wheel for shortcut-only panels (`Display`, `Tasks`, `Workflows`, `Clipboard`, `Shortcuts`, `Windows`, `Shell`, `Wallpaper`, `Tuner`) |
| `Super + Shift + \`` | **Quick Shell Drawer** | Drop-down terminal overlay with persistent `cwd` & command history |
| `Super + Shift + T` | **Compositor Tuner** | Live Hyprland gaps, rounding, opacity, blur & shadow inspector drawer |
| `PrintScreen` | **Capture & Record** | GNOME-style toolbar for Region/Window/Screen screenshots, OCR & `wf-recorder` video |
| `Super + Shift + D` | **Display Studio** | Multi-monitor layout, resolution, refresh rate & scaling dialog |
| `Super + Shift + F` | **Workflows Studio** | Build and run multi-step automated workflows |
| `Super + R` | **Task Runner** | Execute saved developer commands and scripts |
| `Super + Shift + /` | **Shortcuts Cheatsheet** | Live overview of active Hyprland keybindings |
| `Super + Shift + L` | **Toggle Lite Mode** | Toggle between maximum visual eye candy and raw gaming FPS |
| `Super + Shift + M` | **System Monitor** | Live CPU, Memory, Swap, and top process monitor |
| `Super + K` | **Omnibar** | Global launcher and command runner |
| `Super + W` | **Wallpaper Theme Picker** | Extract themes from wallpapers or select palettes |

---

## 🕹️ CLI & IPC Command Cheat Sheet

Quickshell includes an IPC interface via `qs` to automate and control any component from the terminal or external scripts:

```bash
# UI Panels
qs -c antigravity ipc call search toggle            # App Launcher
qs -c antigravity ipc call antigravity toggle       # Antigravity AI HUD
qs -c antigravity ipc call clipboard toggle         # Clipboard History
qs -c antigravity ipc call session toggle           # Power / Session Menu
qs -c antigravity ipc call systemMonitor toggle     # System Monitor (CPU/RAM/SWAP/NET/GPU0)
qs -c antigravity ipc call fileManager toggle       # Native File Manager Drawer (Super + E)
qs -c antigravity ipc call quake toggle             # Quick Shell / Quake Drop-Down Drawer (Super + Shift + `)
qs -c antigravity ipc call capture toggle           # GNOME-Style Capture & Record Toolbar (PrintScreen)
qs -c antigravity ipc call tuner toggle             # Live Hyprland Compositor Tuner (Super + Shift + T)
qs -c antigravity ipc call tuner preset bento       # Apply tuner preset: clean | bento | sharp | dreamy
qs -c antigravity ipc call wallhaven toggle         # In-Shell Wallhaven Wallpaper Browser
qs -c antigravity ipc call depthClock toggle        # Depth-Layered Clock Behind Wallpaper Subject
qs -c antigravity ipc call focus toggle             # Focus / Pomodoro Timer Widget
qs -c antigravity ipc call focus start 25           # Start 25m Focus session (Auto-DND)
qs -c antigravity ipc call visualizer toggle        # Bottom Audio Edge Glow Shader
qs -c antigravity ipc call teams toggle             # Native Microsoft Teams Panel
qs -c antigravity ipc call habits toggle            # Daily Habits Desktop Widget
qs -c antigravity ipc call hackerNews toggle        # Hacker News Desktop Widget
qs -c antigravity ipc call glass style material     # Switch mode: plastic | appleGlass | material
qs -c antigravity ipc call wallpaper transition ink # Set GLSL transition (ink/ripple/wipe/zoom/burn/fade)

# Performance Modes
qs -c antigravity ipc call liteMode toggle          # Toggle Lite Mode on/off
qs -c antigravity ipc call liteMode status          # Print "enabled" or "disabled"

# Theming & Wallpaper
qs -c antigravity ipc call theme next               # Cycle to next theme
qs -c antigravity ipc call theme prev               # Cycle to previous theme
qs -c antigravity ipc call theme set "askmeidentity"# Set theme: askmeidentity, cyberpunk, arythmatic, catppuccin, tokyonight, nord
qs -c antigravity ipc call wallpaper next           # Cycle wallpaper
qs -c antigravity ipc call wallpaper themeMode      # Lock wallpaper to active theme

# Shaders (via hyprshade)
hyprshade on crt                                    # Enable vintage CRT scanlines & curvature
hyprshade on night-light                            # Enable warm blue-light filter (~3200K)
hyprshade on vibrance                               # Boost saturation & dynamic range
hyprshade on grayscale                              # Monochromatic B&W reading mode
hyprshade off                                       # Revert to standard display
```

---

## 📂 Project Architecture

```
custom_quickshell/
├── shell.qml                         # Root ShellRoot entrypoint & window registrations
├── theme/
│   └── Theme.qml                     # Palette definitions, semantic tokens & theme switcher
├── bar/
│   ├── TopBar.qml                    # Top Layer-Shell panel hosting floating pills
│   ├── AntigravityIsland.qml         # Dynamic center island with live FFT visualizer & aura
│   ├── WorkspacePill.qml             # Hyprland workspace switcher dots & focus ring
│   ├── ActiveWindowPill.qml          # Active application title indicator
│   ├── SystemPill.qml                # Telemetry pill: CPU, RAM, and Tri-State Battery
│   └── BatteryPill.qml               # Percentage / Time / Watts toggle component
├── panels/
│   ├── ControlCenter.qml             # Full quick-settings panel (WiFi, BT, Audio, Shaders)
│   ├── MediaDropdown.qml             # Floating frosted mini-player beneath dynamic island
│   ├── WorkspacePreview.qml          # Live workspace preview popup
│   ├── AntigravityPanel.qml          # Full agent HUD & brain inspector
│   ├── Omnibar.qml                   # Universal Spotlight & application suite (math, apps, conversions)
│   ├── ClipboardManager.qml          # Visual clipboard history manager
│   ├── DockerManager.qml             # Docker container manager & log viewer
│   ├── SystemMonitor.qml             # Live resource monitor & process killer
│   ├── WhatsAppPanel.qml             # WhatsApp session manager & QR viewer
│   ├── CaptureToolbar.qml            # GNOME-style screenshot, OCR & wf-recorder toolbar
│   ├── HyprlandTuner.qml             # Live Hyprland layout & compositor inspector
│   ├── WallhavenBrowser.qml          # In-shell Wallhaven wallpaper browser
│   ├── RadialPieMenu.qml             # 9-slice gesture-driven radial launcher
│   └── SessionDialog.qml             # Power, lock, and session modal
├── bin/                              # Unified binary dispatchers (auto-executes Rust with Python fallback)
│   ├── agy-tools                     # Multi-call binary CLI dispatcher
│   ├── fast_system_stats             # Sub-millisecond procfs telemetry
│   ├── system_monitor                # Process telemetry & memory sorter
│   ├── cliphist_helper               # Wayland clipboard history & disk cache
│   ├── extract_media_color           # Vibrant Catmull-Rom album art color extractor
│   ├── audio_beat_tracker            # Hardware SIMD real FFT 4-band audio visualizer
│   └── docker_manager                # Sub-200ms Docker container & image manager
├── rust/                             # High-performance native Rust engine source
│   ├── Cargo.toml                    # Release LTO configuration
│   └── src/
│       ├── main.rs                   # Multi-call argv[0] routing entrypoint (agy-tools)
│       └── tools/                    # Native implementations of core telemetry tools
├── services/
│   ├── AudioVisualizerService.qml    # PipeWire FFT streaming client (with Lite Mode controls)
│   ├── MediaService.qml              # MPRIS media player controller & album art color extractor
│   ├── BatteryService.qml            # D-Bus & sysfs tri-state power manager
│   ├── ShellState.qml                # Global UI state, IPC handlers, and persistent settings
│   └── AntigravityService.qml        # Real-time Antigravity trajectory telemetry
├── hypr/                             # Complete Hyprland compositor setup
│   ├── hyprland.lua                  # Primary modern Lua compositor config
│   ├── hyprland.conf                 # Alternative standard .conf provider
│   ├── hyprlock.conf                 # Lock screen configuration
│   ├── hyprlock-colors.conf          # Dynamic lock screen theme colors
│   ├── shaders/                      # Hardware GLSL 300 ES shaders (CRT, Night Light, Vibrance)
│   └── scripts/                      # Window rules, scratchpad, and shell launch helpers
└── scripts/
    ├── apply_hyprland_theme.py       # Live compositor border & shadow syncer (Lua eval)
    ├── apply_system_theme.py         # Master theme pipeline (GTK, Hyprland, Hyprlock)
    ├── audio_beat_tracker.py         # Sub-20ms PipeWire audio FFT analyzer
    ├── extract_media_color.py        # Dominant color extractor from album artwork
    └── get_jira_tasks.py             # Secure Jira task loader for desktop widget
```

---

## 📜 License

Released under the **MIT License**. Created and maintained by [Alvin Ben George](https://github.com/alvinbengeorge).
