pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
    id: theme

    // Active Theme Management
    readonly property var builtInKeys: ["deepspace", "askmeidentity", "arythmatic", "catppuccin", "tokyonight", "nord", "cyberpunk", "gruvbox"]
    property var customPalettes: ({})
    property var customThemeKeys: []

    readonly property var themeKeys: {
        return builtInKeys.concat(customThemeKeys || []);
    }

    property int currentThemeIndex: 0
    property string currentThemeKey: (themeKeys && themeKeys.length > currentThemeIndex) ? themeKeys[currentThemeIndex] : "deepspace"
    property bool isLoaded: false

    property string stateDir: Quickshell.env("HOME") + "/.local/state/quickshell/user"
    property string stateFile: stateDir + "/antigravity-theme.json"
    property string customThemesFile: stateDir + "/antigravity-custom-themes.json"

    Timer {
        id: fileWriteTimer
        interval: 50
        repeat: false
        onTriggered: {
            themeFileView.writeAdapter();
        }
    }

    FileView {
        id: themeFileView
        path: theme.stateFile

        watchChanges: false
        onAdapterUpdated: fileWriteTimer.restart()
        onLoaded: {
            if (themeAdapter.currentTheme) {
                const idx = theme.themeKeys.indexOf(themeAdapter.currentTheme);
                if (idx !== -1) {
                    theme.currentThemeIndex = idx;
                }
            }
            const persistedFromWp = Boolean(themeAdapter.fromWallpaper);
            const persistedFromArt = Boolean(themeAdapter.fromMediaArt);
            if (persistedFromArt) {
                theme._suppressFromWpNotify = true;
                theme.fromMediaArtActive = true;
            } else if (persistedFromWp) {
                theme._suppressFromWpNotify = true;
                theme.fromWallpaperActive = true;
            }
            theme.isLoaded = true;
            if (!persistedFromWp && !persistedFromArt) {
                theme.syncKitty();
                theme.syncSystemTheme();
                theme.syncHyprlock();
            }
        }
        onLoadFailed: error => {
            console.log("Antigravity theme state not found or error, creating default:", error);
            theme.isLoaded = true;
            theme.syncKitty();
            theme.syncSystemTheme();
            theme.syncHyprlock();
            themeAdapter.currentTheme = theme.currentThemeKey;
            themeAdapter.fromWallpaper = theme.fromWallpaperActive;
            themeAdapter.fromMediaArt = theme.fromMediaArtActive;
            fileWriteTimer.restart();
        }

        adapter: JsonAdapter {
            id: themeAdapter
            property string currentTheme: "deepspace"
            property bool fromWallpaper: false
            property bool fromMediaArt: false
        }
    }

    // Preload cached temporary wallpaper palette so From WP restores with zero color flash on startup
    FileView {
        id: cachedTempWpView
        path: theme.stateDir + "/temp-wallpaper-theme.json"
        watchChanges: false
        onLoaded: {
            if ((theme.fromWallpaperActive || theme.fromMediaArtActive) && !theme.tempWallpaperPalette && cachedTempWpAdapter.theme && cachedTempWpAdapter.theme.id) {
                theme.tempWallpaperPalette = cachedTempWpAdapter.theme;
            }
        }
        onLoadFailed: {}
        adapter: JsonAdapter {
            id: cachedTempWpAdapter
            property var theme: null
        }
    }

    // Custom themes file loader
    Timer {
        id: customThemesWriteTimer
        interval: 50
        repeat: false
        onTriggered: {
            customThemesFileView.writeAdapter();
        }
    }

    FileView {
        id: customThemesFileView
        path: theme.customThemesFile
        watchChanges: true
        onAdapterUpdated: customThemesWriteTimer.restart()
        onLoaded: {
            try {
                if (customThemesAdapter.themes) {
                    theme.customPalettes = customThemesAdapter.themes;
                    theme.customThemeKeys = Object.keys(customThemesAdapter.themes);
                    if (themeAdapter.currentTheme) {
                        const idx = theme.themeKeys.indexOf(themeAdapter.currentTheme);
                        if (idx !== -1) {
                            theme.currentThemeIndex = idx;
                        }
                    }
                }
            } catch(e) {
                console.log("Error loading custom themes:", e);
            }
        }
        onLoadFailed: error => {
            theme.customPalettes = {};
            theme.customThemeKeys = [];
        }

        adapter: JsonAdapter {
            id: customThemesAdapter
            property var themes: ({})
        }
    }

    // Auto-cycle every 5 minutes (300,000 ms)
    property bool autoCycle: false
    property int cycleInterval: 300000

    property var cycleTimer: Timer {
        interval: theme.cycleInterval
        running: theme.autoCycle
        repeat: true
        onTriggered: theme.nextTheme()
    }

    readonly property string activeSyncKey: ((theme.fromWallpaperActive || theme.fromMediaArtActive) && theme.tempWallpaperPalette) ? "temp_wallpaper" : theme.currentThemeKey

    function syncKitty() {
        Quickshell.execDetached([Quickshell.env("HOME") + "/Desktop/personal/custom_quickshell/bin/apply_kitty_theme", theme.activeSyncKey]);
    }

    function syncSystemTheme() {
        // Native Rust apply_system_theme internally handles GTK, Qt, Hyprlock, Hyprland, Zed, and Spotifast
        Quickshell.execDetached([Quickshell.env("HOME") + "/Desktop/personal/custom_quickshell/bin/apply_system_theme", theme.activeSyncKey]);
    }

    // Note: syncHyprlock is NOT called separately; apply_system_theme handles it
    // to avoid double-invocation
    function syncHyprlock() {
        Quickshell.execDetached([Quickshell.env("HOME") + "/Desktop/personal/custom_quickshell/bin/apply_hyprlock_theme", theme.activeSyncKey]);
    }

    onCurrentThemeKeyChanged: {
        if (theme.isLoaded) {
            themeAdapter.currentTheme = theme.currentThemeKey;
            fileWriteTimer.restart();
        }
        if (!theme.fromWallpaperActive && !theme.fromMediaArtActive) {
            theme.syncKitty();
            theme.syncSystemTheme(); // hyprlock is updated inside this
        }
    }
    function nextTheme() {
        theme.currentThemeIndex = (theme.currentThemeIndex + 1) % theme.themeKeys.length;
    }

    function prevTheme() {
        theme.currentThemeIndex = (theme.currentThemeIndex - 1 + theme.themeKeys.length) % theme.themeKeys.length;
    }

    property bool fromWallpaperActive: false
    property bool fromMediaArtActive: false
    property var tempWallpaperPalette: null
    property bool isExtractingWallpaper: false
    property string _pendingWpPath: ""
    property bool _suppressFromWpNotify: false
    property bool _switchingDynamicSource: false

    onFromWallpaperActiveChanged: {
        if (theme.isLoaded) {
            themeAdapter.fromWallpaper = theme.fromWallpaperActive;
            fileWriteTimer.restart();
        }
        if (theme._switchingDynamicSource) {
            return;
        }
        if (theme.fromWallpaperActive) {
            const wp = theme._pendingWpPath;
            theme._pendingWpPath = "";
            theme.extractTemporaryWallpaperTheme(wp, false);
        } else if (!theme.fromMediaArtActive) {
            theme.tempWallpaperPalette = null;
            Quickshell.execDetached(["rm", "-f", theme.stateDir + "/temp-wallpaper-theme.json"]);
            theme.syncKitty();
            theme.syncSystemTheme(); // hyprlock updated inside
            if (!theme._suppressFromWpNotify) {
                Quickshell.execDetached(["notify-send", "-a", "Antigravity", "Theme Mode", "Reverted to saved theme: " + theme.themeName]);
            }
            theme._suppressFromWpNotify = false;
        }
    }

    onFromMediaArtActiveChanged: {
        if (theme.isLoaded) {
            themeAdapter.fromMediaArt = theme.fromMediaArtActive;
            fileWriteTimer.restart();
        }
        if (theme._switchingDynamicSource) {
            return;
        }
        if (theme.fromMediaArtActive) {
            const art = theme._pendingWpPath;
            theme._pendingWpPath = "";
            if (art && art.length > 0) {
                theme.extractTemporaryWallpaperTheme(art, true);
            } else {
                theme._suppressFromWpNotify = false;
            }
        } else if (!theme.fromWallpaperActive) {
            theme.tempWallpaperPalette = null;
            Quickshell.execDetached(["rm", "-f", theme.stateDir + "/temp-wallpaper-theme.json"]);
            theme.syncKitty();
            theme.syncSystemTheme(); // hyprlock updated inside
            if (!theme._suppressFromWpNotify) {
                Quickshell.execDetached(["notify-send", "-a", "Antigravity", "Theme Mode", "Reverted to saved theme: " + theme.themeName]);
            }
            theme._suppressFromWpNotify = false;
        }
    }

    function toggleFromWallpaper(wallpaperPath) {
        if (!theme.fromWallpaperActive) {
            theme._pendingWpPath = wallpaperPath || "";
            if (theme.fromMediaArtActive) {
                theme._switchingDynamicSource = true;
                theme.fromMediaArtActive = false;
                theme._switchingDynamicSource = false;
            }
            theme.fromWallpaperActive = true;
        } else {
            theme.fromWallpaperActive = false;
        }
    }

    function toggleFromMediaArt(artPath) {
        if (!theme.fromMediaArtActive) {
            theme._pendingWpPath = artPath || "";
            if (theme.fromWallpaperActive) {
                theme._switchingDynamicSource = true;
                theme.fromWallpaperActive = false;
                theme._switchingDynamicSource = false;
            }
            theme.fromMediaArtActive = true;
        } else {
            theme.fromMediaArtActive = false;
        }
    }

    function setTheme(name) {
        if (theme.fromWallpaperActive || theme.fromMediaArtActive) {
            theme._switchingDynamicSource = true;
            theme.fromWallpaperActive = false;
            theme.fromMediaArtActive = false;
            theme._switchingDynamicSource = false;
            theme.tempWallpaperPalette = null;
            Quickshell.execDetached(["rm", "-f", theme.stateDir + "/temp-wallpaper-theme.json"]);
        }
        const idx = theme.themeKeys.indexOf(name);
        if (idx !== -1) {
            theme.currentThemeIndex = idx;
        }
    }

    function isCustomTheme(key) {
        return Boolean(theme.customPalettes && theme.customPalettes[key]);
    }

    function addCustomTheme(themeObj) {
        if (!themeObj || !themeObj.id) return;
        const current = Object.assign({}, theme.customPalettes);
        current[themeObj.id] = themeObj;
        theme.customPalettes = current;
        theme.customThemeKeys = Object.keys(current);
        customThemesAdapter.themes = current;
        customThemesWriteTimer.restart();
    }

    function deleteCustomTheme(key) {
        if (!theme.customPalettes || !theme.customPalettes[key]) return;
        const current = Object.assign({}, theme.customPalettes);
        delete current[key];
        theme.customPalettes = current;
        theme.customThemeKeys = Object.keys(current);
        customThemesAdapter.themes = current;
        customThemesWriteTimer.restart();
        if (theme.currentThemeKey === key) {
            theme.setTheme("deepspace");
        }
    }

    // Process to extract temporary theme from current wallpaper (not saved)
    Process {
        id: wpTempExtractProc
        stdout: StdioCollector {
            onStreamFinished: {
                theme.isExtractingWallpaper = false;
                try {
                    const newTheme = JSON.parse(text.trim());
                    if (newTheme && newTheme.id) {
                        theme.tempWallpaperPalette = newTheme;
                        Quickshell.execDetached([Quickshell.env("HOME") + "/Desktop/personal/custom_quickshell/bin/apply_kitty_theme", "temp_wallpaper"]);
                        Quickshell.execDetached([Quickshell.env("HOME") + "/Desktop/personal/custom_quickshell/bin/apply_system_theme", "temp_wallpaper"]);
                        // hyprlock sync is handled inside apply_system_theme — no separate call needed
                        const quiet = theme._suppressFromWpNotify;
                        theme._suppressFromWpNotify = false;
                        if (!quiet) {
                            Quickshell.execDetached(["notify-send", "-a", "Antigravity", "Wallpaper Theme (Live)", "Adapted temporary palette to wallpaper."]);
                        }
                    }
                } catch(e) {
                    console.log("Error extracting temporary wallpaper theme:", e);
                }
            }
        }
    }

    function extractTemporaryWallpaperTheme(wallpaperPath, quiet) {
        if (!wallpaperPath || wallpaperPath.length === 0) return;
        theme.isExtractingWallpaper = true;
        if (quiet === true) theme._suppressFromWpNotify = true;
        wpTempExtractProc.running = false;
        wpTempExtractProc.command = [
            Quickshell.env("HOME") + "/Desktop/personal/custom_quickshell/bin/extract_wallpaper_theme",
            wallpaperPath,
            "--temp"
        ];
        wpTempExtractProc.running = true;
    }

    // Process to extract and permanently save theme from wallpaper
    Process {
        id: wpExtractProc
        stdout: StdioCollector {
            onStreamFinished: {
                theme.isExtractingWallpaper = false;
                try {
                    const newTheme = JSON.parse(text.trim());
                    if (newTheme && newTheme.id) {
                        theme.addCustomTheme(newTheme);
                        theme.setTheme(newTheme.id);
                        Quickshell.execDetached(["notify-send", "-a", "Antigravity", "Theme Saved", "Saved '" + newTheme.name + "' into custom themes."]);
                    }
                } catch(e) {
                    console.log("Error extracting wallpaper theme:", e);
                }
            }
        }
    }

    function createThemeFromCurrentWallpaper(wallpaperPath) {
        theme.isExtractingWallpaper = true;
        const wp = wallpaperPath || "";
        wpExtractProc.command = [
            Quickshell.env("HOME") + "/Desktop/personal/custom_quickshell/bin/extract_wallpaper_theme",
            wp
        ];
        wpExtractProc.running = true;
    }

    // Process to create custom theme
    Process {
        id: customCreateProc
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const newTheme = JSON.parse(text.trim());
                    if (newTheme && newTheme.id) {
                        theme.addCustomTheme(newTheme);
                        theme.setTheme(newTheme.id);
                        Quickshell.execDetached(["notify-send", "-a", "Antigravity", "Theme Created", "Theme '" + newTheme.name + "' created and applied."]);
                    }
                } catch(e) {
                    console.log("Error creating custom theme:", e);
                }
            }
        }
    }

    function createCustomTheme(name, primaryHex, secondaryHex, baseDarkHex) {
        customCreateProc.command = [
            Quickshell.env("HOME") + "/Desktop/personal/custom_quickshell/bin/create_custom_theme",
            "--name", name || "Custom Theme",
            "--primary", primaryHex || "#38BDF8",
            "--secondary", secondaryHex || "#A78BFA",
            "--base", baseDarkHex || "#090D14"
        ];
        customCreateProc.running = true;
    }

    readonly property var builtInPalettes: ({
        "arythmatic": {
            "name": "Arythmatic",
            "wallpaper": "/home/alvin/Pictures/Wallpapers/arythmatic-obsidian.png",
            "gtkTheme": "Obsidian-flow-yellow-dark",
            "bgBase": "#080B10",
            "bgSurface": "#0E131C",
            "bgSurfaceGlass": "#F20E131C",
            "bgModal": "#131926",
            "bgCard": "#171F2E",
            "bgPill": "#141B29",
            "bgHover": "#222C40",
            "bgActive": "#2D3A54",
            "borderDim": "#1C2536",
            "borderGlow": "#45FFAA00",
            "borderActive": "#FFAA00",
            "accentViolet": "#FFAA00",
            "accentIndigo": "#FF8C00",
            "accentCyan": "#FFC533",
            "accentSky": "#FFAA00",
            "accentEmerald": "#00C758",
            "accentAmber": "#FFAA00",
            "accentRose": "#F43F5E",
            "textPrimary": "#F8FAFC",
            "textSecondary": "#CBD5E1",
            "textMuted": "#8E9EB5",
            "textOnAccent": "#000000"
        },
        "askmeidentity": {
            "name": "AskMeIdentity",
            "wallpaper": "/home/alvin/Pictures/Wallpapers/fedora-neon-blue-black.jpg",
            "gtkTheme": "Obsidian-flow-blue-dark",
            "bgBase": "#080B11",
            "bgSurface": "#0E1522",
            "bgSurfaceGlass": "#F20E1522",
            "bgModal": "#131D2E",
            "bgCard": "#172338",
            "bgPill": "#141F32",
            "bgHover": "#223352",
            "bgActive": "#2E446D",
            "borderDim": "#1C2B42",
            "borderGlow": "#452962FF",
            "borderActive": "#2962FF",
            "accentViolet": "#60B01C",
            "accentIndigo": "#1965D8",
            "accentCyan": "#00F0FF",
            "accentSky": "#2962FF",
            "accentEmerald": "#60B01C",
            "accentAmber": "#F59E0B",
            "accentRose": "#F43F5E",
            "textPrimary": "#F8FAFC",
            "textSecondary": "#CBD5E1",
            "textMuted": "#8295AD",
            "textOnAccent": "#FFFFFF"
        },
        "deepspace": {
            "name": "Deep Space",
            "wallpaper": "/home/alvin/Pictures/Wallpapers/fedora-neon-blue-black.jpg",
            "gtkTheme": "Obsidian-flow-blue-dark",
            "bgBase": "#090D14",
            "bgSurface": "#0F172A",
            "bgSurfaceGlass": "#F20B0F17",
            "bgModal": "#0D1322",
            "bgCard": "#131C2E",
            "bgPill": "#141D2D",
            "bgHover": "#1E2B43",
            "bgActive": "#28395A",
            "borderDim": "#1E293B",
            "borderGlow": "#4038BDF8",
            "borderActive": "#6366F1",
            "accentViolet": "#A78BFA",
            "accentIndigo": "#818CF8",
            "accentCyan": "#22D3EE",
            "accentSky": "#38BDF8",
            "accentEmerald": "#34D399",
            "accentAmber": "#FBBF24",
            "accentRose": "#FB7185",
            "textPrimary": "#F8FAFC",
            "textSecondary": "#CBD5E1",
            "textMuted": "#94A3B8",
            "textOnAccent": "#FFFFFF"
        },
        "catppuccin": {
            "name": "Catppuccin Mocha",
            "wallpaper": "/home/alvin/Pictures/Wallpapers/wallhaven-rqyoo1.png",
            "gtkTheme": "Obsidian-flow-purple-dark",
            "bgBase": "#11111B",
            "bgSurface": "#181825",
            "bgSurfaceGlass": "#F2181825",
            "bgModal": "#1E1E2E",
            "bgCard": "#24273A",
            "bgPill": "#26283D",
            "bgHover": "#363A4F",
            "bgActive": "#494D64",
            "borderDim": "#313244",
            "borderGlow": "#40CBA6F7",
            "borderActive": "#CBA6F7",
            "accentViolet": "#DDB6F2",
            "accentIndigo": "#B4BEFE",
            "accentCyan": "#89DCEB",
            "accentSky": "#74C7EC",
            "accentEmerald": "#A6E3A1",
            "accentAmber": "#F9E2AF",
            "accentRose": "#F38BA8",
            "textPrimary": "#CDD6F4",
            "textSecondary": "#BAC2DE",
            "textMuted": "#A6ADC8",
            "textOnAccent": "#FFFFFF"
        },
        "tokyonight": {
            "name": "Tokyo Night",
            "wallpaper": "/home/alvin/Pictures/Wallpapers/fedora-neon.jpg",
            "gtkTheme": "Obsidian-flow-blue-dark",
            "bgBase": "#16161E",
            "bgSurface": "#1A1B26",
            "bgSurfaceGlass": "#F21A1B26",
            "bgModal": "#1F2335",
            "bgCard": "#24283B",
            "bgPill": "#222638",
            "bgHover": "#2F3549",
            "bgActive": "#3B4261",
            "borderDim": "#292E42",
            "borderGlow": "#407AA2F7",
            "borderActive": "#7AA2F7",
            "accentViolet": "#C0CAF5",
            "accentIndigo": "#7AA2F7",
            "accentCyan": "#7DCFFF",
            "accentSky": "#2AC3DE",
            "accentEmerald": "#9ECE6A",
            "accentAmber": "#E0AF68",
            "accentRose": "#F7768E",
            "textPrimary": "#C0CAF5",
            "textSecondary": "#A9B1D6",
            "textMuted": "#787C99",
            "textOnAccent": "#FFFFFF"
        },
        "nord": {
            "name": "Nord Frost",
            "wallpaper": "/home/alvin/Pictures/Wallpapers/wallhaven-nrd9oj.jpg",
            "gtkTheme": "Obsidian-flow-gray-dark",
            "bgBase": "#242933",
            "bgSurface": "#2E3440",
            "bgSurfaceGlass": "#F22E3440",
            "bgModal": "#3B4252",
            "bgCard": "#383F4D",
            "bgPill": "#333A47",
            "bgHover": "#434C5E",
            "bgActive": "#4C566A",
            "borderDim": "#434C5E",
            "borderGlow": "#4088C0D0",
            "borderActive": "#88C0D0",
            "accentViolet": "#D0A8C7",
            "accentIndigo": "#5E81AC",
            "accentCyan": "#8FBCBB",
            "accentSky": "#88C0D0",
            "accentEmerald": "#A3BE8C",
            "accentAmber": "#EBCB8B",
            "accentRose": "#BF616A",
            "textPrimary": "#ECEFF4",
            "textSecondary": "#E5E9F0",
            "textMuted": "#98A2B3",
            "textOnAccent": "#FFFFFF"
        },
        "cyberpunk": {
            "name": "Cyberpunk Neon",
            "wallpaper": "/home/alvin/Pictures/Wallpapers/wallhaven-95kpwx.jpg",
            "gtkTheme": "Obsidian-flow-red-dark",
            "bgBase": "#08040C",
            "bgSurface": "#0F0A1C",
            "bgSurfaceGlass": "#F20F0A1C",
            "bgModal": "#18122B",
            "bgCard": "#21193D",
            "bgPill": "#1E1735",
            "bgHover": "#322353",
            "bgActive": "#462F76",
            "borderDim": "#2D1F4E",
            "borderGlow": "#50FF007F",
            "borderActive": "#FF007F",
            "accentViolet": "#FF79C6",
            "accentIndigo": "#BD93F9",
            "accentCyan": "#00F0FF",
            "accentSky": "#38BDF8",
            "accentEmerald": "#10E599",
            "accentAmber": "#FFE600",
            "accentRose": "#FF007F",
            "textPrimary": "#FFF0FA",
            "textSecondary": "#F1B7EE",
            "textMuted": "#BA93B9",
            "textOnAccent": "#FFFFFF"
        },
        "gruvbox": {
            "name": "Gruvbox Warm",
            "wallpaper": "/home/alvin/Pictures/Wallpapers/wallhaven-48wlq2.jpg",
            "gtkTheme": "Obsidian-flow-yellow-dark",
            "bgBase": "#1D2021",
            "bgSurface": "#282828",
            "bgSurfaceGlass": "#F2282828",
            "bgModal": "#32302F",
            "bgCard": "#3C3836",
            "bgPill": "#32302F",
            "bgHover": "#504945",
            "bgActive": "#665C54",
            "borderDim": "#3C3836",
            "borderGlow": "#40FABD2F",
            "borderActive": "#FABD2F",
            "accentViolet": "#E095AA",
            "accentIndigo": "#83A598",
            "accentCyan": "#8EC07C",
            "accentSky": "#83A598",
            "accentEmerald": "#B8BB26",
            "accentAmber": "#FABD2F",
            "accentRose": "#FB4934",
            "textPrimary": "#EBDBB2",
            "textSecondary": "#D5C4A1",
            "textMuted": "#A89984",
            "textOnAccent": "#FFFFFF"
        }
    })

    readonly property var palettes: {
        const merged = Object.assign({}, builtInPalettes);
        if (theme.customPalettes) {
            for (const k in theme.customPalettes) {
                merged[k] = theme.customPalettes[k];
            }
        }
        return merged;
    }

    readonly property var currentPalette: {
        if (theme.fromWallpaperActive && theme.tempWallpaperPalette) {
            return theme.tempWallpaperPalette;
        }
        return palettes[currentThemeKey] || palettes["deepspace"];
    }

    // Dynamic Reactive Colors
    readonly property color bgBase: currentPalette.bgBase
    readonly property color bgSurface: currentPalette.bgSurface
    readonly property color bgSurfaceGlass: currentPalette.bgSurfaceGlass
    readonly property color bgModal: currentPalette.bgModal
    readonly property color bgCard: currentPalette.bgCard
    readonly property color bgPill: currentPalette.bgPill
    readonly property color bgHover: currentPalette.bgHover
    readonly property color bgActive: currentPalette.bgActive

    readonly property color borderDim: currentPalette.borderDim
    readonly property color borderGlow: currentPalette.borderGlow
    readonly property color borderActive: currentPalette.borderActive

    // Neon Accents
    readonly property color accentViolet: currentPalette.accentViolet
    readonly property color accentIndigo: currentPalette.accentIndigo
    readonly property color accentCyan: currentPalette.accentCyan
    readonly property color accentSky: currentPalette.accentSky
    readonly property color accentEmerald: currentPalette.accentEmerald
    readonly property color accentAmber: currentPalette.accentAmber
    readonly property color accentRose: currentPalette.accentRose

    // Text Colors
    readonly property color textPrimary: currentPalette.textPrimary
    readonly property color textSecondary: currentPalette.textSecondary
    readonly property color textMuted: currentPalette.textMuted
    readonly property color textOnAccent: currentPalette.textOnAccent

    // Dimensions
    readonly property int barHeight: 44
    readonly property int pillRadius: 22
    readonly property int cardRadius: 16
    readonly property int smallRadius: 8

    // Fonts (resolved dynamically to actual installed font families and presets)
    function _resolveFont(candidates, fallback) {
        var available = Qt.fontFamilies();
        for (var i = 0; i < candidates.length; i++) {
            if (available.indexOf(candidates[i]) !== -1) return candidates[i];
        }
        return fallback;
    }

    readonly property var fontPresets: ({
        "cupertino": {
            ui: ["SF Pro Display", "SF Pro Text", "system-ui", "sans-serif"],
            mono: ["JetBrainsMono Nerd Font", "JetBrainsMono Nerd Font Mono", "monospace"]
        },
        "nordic": {
            ui: ["Plus Jakarta Sans", "Inter", "sans-serif"],
            mono: ["FiraCode Nerd Font", "Fira Code", "monospace"]
        },
        "google": {
            ui: ["Google Sans", "Adwaita Sans", "sans-serif"],
            mono: ["Adwaita Mono", "Noto Sans Mono", "monospace"]
        }
    })

    property string fontPreset: "cupertino"

    readonly property string fontFamily: {
        var p = fontPresets[theme.fontPreset] || fontPresets["cupertino"];
        return _resolveFont(p.ui, "sans-serif");
    }

    readonly property string fontMono: {
        var p = fontPresets[theme.fontPreset] || fontPresets["cupertino"];
        return _resolveFont(p.mono, "monospace");
    }

    // Theme metadata
    readonly property string themeName: currentPalette.name
    readonly property string currentWallpaper: currentPalette.wallpaper || ""

    // Liquid Glass Design Tokens (Apple Style)
    readonly property color glassSpecular: Qt.rgba(1, 1, 1, 0.45)
    readonly property color glassBorder: Qt.rgba(1, 1, 1, 0.28)
    readonly property color glassFillTop: Qt.rgba(1, 1, 1, 0.12)
    readonly property color glassFillBottom: Qt.rgba(1, 1, 1, 0.03)

    // Material Design 3 (M3 Expressive) Semantic Tonal Tokens
    readonly property color _m3Seed: Qt.lighter(theme.accentViolet, 1.35)
    readonly property color _m3SecSeed: Qt.lighter(theme.accentCyan, 1.25)
    readonly property color m3SurfaceLowest: Qt.darker(theme.bgBase, 1.15)
    readonly property color m3SurfaceLow: Qt.tint(theme.bgBase, Qt.alpha(_m3Seed, 0.07))
    readonly property color m3Surface: Qt.tint(theme.bgBase, Qt.alpha(_m3Seed, 0.13))
    readonly property color m3SurfaceHigh: Qt.tint(theme.bgBase, Qt.alpha(_m3Seed, 0.19))
    readonly property color m3SurfaceHighest: Qt.tint(theme.bgBase, Qt.alpha(_m3Seed, 0.26))
    readonly property color m3PrimaryContainer: Qt.tint(theme.bgBase, Qt.alpha(theme.accentViolet, 0.34))
    readonly property color m3OnPrimaryContainer: Qt.lighter(theme.accentViolet, 1.55)
    readonly property color m3SecondaryContainer: Qt.tint(theme.bgBase, Qt.alpha(_m3SecSeed, 0.26))
    readonly property color m3OnSecondaryContainer: Qt.lighter(_m3SecSeed, 1.35)
    readonly property color m3OutlineVariant: Qt.rgba(theme.textPrimary.r, theme.textPrimary.g, theme.textPrimary.b, 0.10)
    readonly property color m3Outline: Qt.rgba(theme.textPrimary.r, theme.textPrimary.g, theme.textPrimary.b, 0.24)
    readonly property int m3RadiusCard: 26
    readonly property int m3RadiusInner: 16
    readonly property int m3RadiusSmall: 5
}
