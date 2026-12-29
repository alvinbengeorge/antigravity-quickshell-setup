pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import "../theme"

Singleton {
    id: root

    property bool antigravityPanelOpen: false
    property bool sessionDialogOpen: false
    property bool launcherOpen: false
    property bool omnibarOpen: false
    property string omnibarInitialQuery: ""
    property bool clipboardOpen: false
    property bool controlCenterOpen: false
    property string controlCenterTab: "controls"
    property bool wallpaperThemeDialogOpen: false
    property string wallpaperThemeTab: "wallpapers"
    property bool displaySettingsOpen: false
    property bool shortcutsOpen: false
    property bool dockerOpen: false
    property bool runnerOpen: false
    property bool quakeOpen: false
    property bool fileManagerOpen: false
    property bool captureToolbarOpen: false
    property bool hyprTunerOpen: false
    property bool wallhavenOpen: false
    property bool workflowsOpen: false
    property bool windowSwitcherOpen: false
    property bool teamsOpen: false
    property bool pieMenuOpen: false
    property int pieInitialSlice: -1
    property bool systemMonitorOpen: false
    property bool mediaCardOpen: false
    property bool workspacePreviewOpen: false
    property bool workspacePreviewHovered: false
    property int hoveredWorkspace: 0
    property real hoveredWorkspaceGlobalX: 16
    property string systemMonitorInitialTab: "ram"
    property bool desktopClockVisible: true
    property bool desktopAntigravityVisible: true
    property bool desktopPullRequestsVisible: true
    property bool desktopJiraVisible: true
    property bool desktopHabitsVisible: true
    property bool desktopHnVisible: true
    property bool desktopFocusVisible: true
    property bool desktopVisualizerVisible: true
    property bool widgetsLocked: false
    property bool desktopContextMenuOpen: false
    property real desktopContextMenuX: 120
    property real desktopContextMenuY: 120
    property real antigravityWidgetHeight: 496
    property real desktopClockHeight: 380
    property bool use24Hour: false
    property bool clockShowCalendar: true
    property string fontPreset: "cupertino"
    property bool liteMode: false
    property bool plasticMode: true
    property string glassStyle: "plastic" // "plastic" | "appleGlass" | "material"
    property var widgetPositions: ({})
    property var recentTimeCities: []
    property int focusTimerRemainingSec: 0
    property int focusTimerTotalSec: 1500
    property bool focusTimerRunning: false
    property bool focusTimerPaused: false
    property bool focusAutoDnd: true
    property bool _focusEnabledDnd: false
    property string focusTimerLabel: "Focus"
    property alias glassButtons: root.plasticMode
    readonly property bool plasticEnabled: plasticMode && !liteMode
    readonly property bool appleGlassEnabled: plasticEnabled && (glassStyle === "appleGlass")
    readonly property bool materialEnabled: plasticEnabled && (glassStyle === "material")
    readonly property alias glassEnabled: root.plasticEnabled

    // ── Settings persistence ──────────────────────────────────────────────
    readonly property string shellSettingsPath: Quickshell.env("HOME") + "/.local/state/quickshell/user/shell-settings.json"

    // Save whenever relevant settings change
    onLiteModeChanged: {
        WallpaperService.liteModeActive = root.liteMode;
        if (root.liteMode) {
            Quickshell.execDetached(["systemctl", "--user", "stop", "antigravity-remote"]);
            Quickshell.execDetached(["pkill", "-f", "audio_beat_tracker"]);
            Quickshell.execDetached(["hyprctl", "eval", "hl.config({ decoration = { inactive_opacity = 1.0, blur = { size = 5, passes = 1, xray = true }, shadow = { range = 14, render_power = 2 } } })"]);
        } else {
            Quickshell.execDetached(["systemctl", "--user", "start", "antigravity-remote"]);
            Quickshell.execDetached(["hyprctl", "eval", "hl.config({ decoration = { inactive_opacity = 0.92, blur = { size = 6, passes = 2, xray = false }, shadow = { range = 28, render_power = 4 } } })"]);
        }
        Qt.callLater(root.saveShellSettings);
    }
    onUse24HourChanged:         Qt.callLater(root.saveShellSettings)
    onClockShowCalendarChanged: Qt.callLater(root.saveShellSettings)
    onGlassButtonsChanged:      Qt.callLater(root.saveShellSettings)
    onGlassStyleChanged:        Qt.callLater(root.saveShellSettings)
    onDesktopClockVisibleChanged:        Qt.callLater(root.saveShellSettings)
    onDesktopAntigravityVisibleChanged:  Qt.callLater(root.saveShellSettings)
    onDesktopPullRequestsVisibleChanged: Qt.callLater(root.saveShellSettings)
    onDesktopJiraVisibleChanged:         Qt.callLater(root.saveShellSettings)
    onDesktopHabitsVisibleChanged:       Qt.callLater(root.saveShellSettings)
    onDesktopHnVisibleChanged:           Qt.callLater(root.saveShellSettings)
    onDesktopFocusVisibleChanged:        Qt.callLater(root.saveShellSettings)
    onDesktopVisualizerVisibleChanged:   Qt.callLater(root.saveShellSettings)
    onWidgetsLockedChanged:              Qt.callLater(root.saveShellSettings)
    onFontPresetChanged: {
        Theme.fontPreset = root.fontPreset;
        Qt.callLater(root.saveShellSettings);
    }

    function saveShellSettings() {
        const payload = JSON.stringify({
            liteMode: root.liteMode,
            use24Hour: root.use24Hour,
            showCalendar: root.clockShowCalendar,
            glassButtons: root.glassButtons,
            glassStyle: root.glassStyle,
            fontPreset: root.fontPreset,
            desktopClockVisible: root.desktopClockVisible,
            desktopAntigravityVisible: root.desktopAntigravityVisible,
            desktopPullRequestsVisible: root.desktopPullRequestsVisible,
            desktopJiraVisible: root.desktopJiraVisible,
            desktopHabitsVisible: root.desktopHabitsVisible,
            desktopHnVisible: root.desktopHnVisible,
            desktopFocusVisible: root.desktopFocusVisible,
            desktopVisualizerVisible: root.desktopVisualizerVisible,
            widgetsLocked: root.widgetsLocked,
            widgetPositions: root.widgetPositions,
            recentTimeCities: root.recentTimeCities
        }, null, 2);
        Quickshell.execDetached([
            "sh",
            "-c",
            "mkdir -p \"$(dirname \"$1\")\" && printf '%s' \"$2\" > \"$1\"",
            "_",
            root.shellSettingsPath,
            payload
        ]);
    }

    function getWidgetPosition(key) {
        if (root.widgetPositions && root.widgetPositions[key] !== undefined) {
            const p = root.widgetPositions[key];
            if (p && typeof p.x === "number" && typeof p.y === "number") {
                return p;
            }
        }
        return null;
    }

    function setWidgetPosition(key, x, y) {
        const copy = Object.assign({}, root.widgetPositions || {});
        copy[key] = { x: Math.round(x), y: Math.round(y) };
        root.widgetPositions = copy;
        Qt.callLater(root.saveShellSettings);
    }

    function resetWidgetPosition(key) {
        const copy = Object.assign({}, root.widgetPositions || {});
        delete copy[key];
        root.widgetPositions = copy;
        Qt.callLater(root.saveShellSettings);
    }

    function resetWidgetPositions() {
        root.widgetPositions = ({});
        Qt.callLater(root.saveShellSettings);
    }

    function recordRecentTimeCity(cityKey) {
        if (!cityKey) return;
        const k = String(cityKey).toLowerCase();
        const next = [k];
        const prev = root.recentTimeCities || [];
        for (let i = 0; i < prev.length; i++) {
            if (prev[i] !== k) next.push(prev[i]);
            if (next.length >= 15) break;
        }
        root.recentTimeCities = next;
        Qt.callLater(root.saveShellSettings);
    }

    Timer {
        id: focusCountdownTimer
        interval: 1000
        repeat: true
        running: root.focusTimerRunning && !root.focusTimerPaused && root.focusTimerRemainingSec > 0
        onTriggered: {
            if (root.focusTimerRemainingSec <= 1) {
                root.focusTimerRemainingSec = 0;
                root.focusTimerRunning = false;
                root.focusTimerPaused = false;
                if (root._focusEnabledDnd) {
                    root._focusEnabledDnd = false;
                    if (NotificationService.dnd) NotificationService.toggleDnd();
                }
                const label = root.focusTimerLabel || "Focus";
                OsdService.show("custom", "Done!", 1.0, "clock", `${label} Complete`, Theme.accentEmerald, false);
                Quickshell.execDetached([
                    "notify-send",
                    "-u", "critical",
                    "-a", "Antigravity",
                    "-i", "alarm-symbolic",
                    "Timer Complete",
                    `${label} finished!`
                ]);
                Quickshell.execDetached([
                    "paplay",
                    "/usr/share/sounds/freedesktop/stereo/alarm-clock-elapsed.oga"
                ]);
            } else {
                root.focusTimerRemainingSec -= 1;
            }
        }
    }

    function startFocusTimer(seconds, label) {
        const secs = Math.max(1, Math.round(seconds));
        root.focusTimerTotalSec = secs;
        root.focusTimerRemainingSec = secs;
        root.focusTimerLabel = label || "Focus";
        root.focusTimerPaused = false;
        root.focusTimerRunning = true;
        if (root.focusAutoDnd && root.focusTimerLabel !== "Break" && !NotificationService.dnd) {
            root._focusEnabledDnd = true;
            NotificationService.toggleDnd();
        }
        const mins = Math.floor(secs / 60);
        const remS = secs % 60;
        const durStr = mins > 0 ? (remS > 0 ? `${mins}m ${remS}s` : `${mins}m`) : `${remS}s`;
        OsdService.show("custom", durStr, 1.0, "clock", `${root.focusTimerLabel} Started`, Theme.accentCyan, false);
    }

    function pauseFocusTimer() {
        if (root.focusTimerRunning) root.focusTimerPaused = true;
    }

    function resumeFocusTimer() {
        if (root.focusTimerRunning && root.focusTimerRemainingSec > 0) root.focusTimerPaused = false;
    }

    function toggleFocusTimerPause() {
        if (!root.focusTimerRunning) {
            root.startFocusTimer(root.focusTimerTotalSec > 0 ? root.focusTimerTotalSec : 1500, root.focusTimerLabel || "Focus");
        } else {
            root.focusTimerPaused = !root.focusTimerPaused;
        }
    }

    function stopFocusTimer() {
        root.focusTimerRunning = false;
        root.focusTimerPaused = false;
        root.focusTimerRemainingSec = 0;
        if (root._focusEnabledDnd) {
            root._focusEnabledDnd = false;
            if (NotificationService.dnd) NotificationService.toggleDnd();
        }
    }

    // Load on startup
    Process {
        id: shellSettingsLoader
        running: true
        command: ["cat", root.shellSettingsPath]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const raw = text.trim();
                    if (raw.length > 0) {
                        const data = JSON.parse(raw);
                        if (typeof data.liteMode === "boolean")     root.liteMode = data.liteMode;
                        if (typeof data.use24Hour === "boolean")    root.use24Hour = data.use24Hour;
                        if (typeof data.showCalendar === "boolean") root.clockShowCalendar = data.showCalendar;
                        if (typeof data.glassButtons === "boolean") root.glassButtons = data.glassButtons;
                        if (typeof data.glassStyle === "string" && (data.glassStyle === "plastic" || data.glassStyle === "appleGlass" || data.glassStyle === "material")) {
                            root.glassStyle = data.glassStyle;
                        }
                        if (typeof data.fontPreset === "string")   root.fontPreset = data.fontPreset;
                        if (typeof data.desktopClockVisible === "boolean") root.desktopClockVisible = data.desktopClockVisible;
                        if (typeof data.desktopAntigravityVisible === "boolean") root.desktopAntigravityVisible = data.desktopAntigravityVisible;
                        if (typeof data.desktopPullRequestsVisible === "boolean") root.desktopPullRequestsVisible = data.desktopPullRequestsVisible;
                        if (typeof data.desktopJiraVisible === "boolean") root.desktopJiraVisible = data.desktopJiraVisible;
                        if (typeof data.desktopHabitsVisible === "boolean") root.desktopHabitsVisible = data.desktopHabitsVisible;
                        if (typeof data.desktopHnVisible === "boolean") root.desktopHnVisible = data.desktopHnVisible;
                        if (typeof data.desktopFocusVisible === "boolean") root.desktopFocusVisible = data.desktopFocusVisible;
                        if (typeof data.desktopVisualizerVisible === "boolean") root.desktopVisualizerVisible = data.desktopVisualizerVisible;
                        if (typeof data.widgetsLocked === "boolean") root.widgetsLocked = data.widgetsLocked;
                        if (data.widgetPositions && typeof data.widgetPositions === "object") {
                            root.widgetPositions = data.widgetPositions;
                        }
                        if (Array.isArray(data.recentTimeCities)) {
                            root.recentTimeCities = data.recentTimeCities;
                        }
                    }
                } catch (e) { /* first run or corrupt – use defaults */ }
            }
        }
    }
    // ─────────────────────────────────────────────────────────────────────

    function toggleLiteMode() {
        root.liteMode = !root.liteMode;
        Quickshell.execDetached([
            "notify-send",
            "-a", "Antigravity",
            root.liteMode ? "Lite Mode Active" : "Standard Mode Active",
            root.liteMode ? "Desktop widgets unloaded, animations stopped. Max graphics performance enabled." : "Desktop widgets and full visual effects restored."
        ]);
    }

    function togglePlasticMode() {
        root.plasticMode = !root.plasticMode;
        Quickshell.execDetached([
            "notify-send",
            "-a", "Antigravity",
            root.plasticMode ? "Plastic Mode Active" : "Flat Style Active",
            root.plasticMode ? "Translucent glossy plastic shaders and depth curvature enabled." : "Standard flat interface mode active."
        ]);
    }

    function setPlasticMode(val: bool) {
        if (root.plasticMode === val) return;
        root.plasticMode = val;
        Quickshell.execDetached([
            "notify-send",
            "-a", "Antigravity",
            root.plasticMode ? "Plastic Mode Active" : "Flat Style Active",
            root.plasticMode ? "Translucent glossy plastic shaders and depth curvature enabled." : "Standard flat interface mode active."
        ]);
    }

    function toggleGlassButtons() {
        root.togglePlasticMode();
    }

    function setGlassStyle(style) {
        let next = "plastic";
        if (style === "appleGlass" || style === "glass") next = "appleGlass";
        else if (style === "material" || style === "m3") next = "material";
        if (root.glassStyle === next) return;
        root.glassStyle = next;
        if (!root.plasticMode) root.plasticMode = true;
        const label = next === "appleGlass" ? "Glass" : (next === "material" ? "Material" : "Plastic");
        const desc = next === "appleGlass"
            ? "Optical Snell refraction & caustics active"
            : (next === "material" ? "Tonal Material You expressive surfaces active" : "Translucent glossy plastic shader active");
        OsdService.show(
            "custom",
            label,
            1.0,
            "sparkles",
            desc,
            Theme.accentCyan,
            false
        );
    }

    function toggleGlassStyle() {
        const order = ["plastic", "appleGlass", "material"];
        const idx = order.indexOf(root.glassStyle);
        root.setGlassStyle(order[(idx + 1) % order.length]);
    }

    function toggleTimeFormat() {
        root.use24Hour = !root.use24Hour;
    }

    // Auto-detect system clock format preference (12h vs 24h)
    Process {
        id: clockFormatDetect
        running: true
        command: ["gsettings", "get", "org.gnome.desktop.interface", "clock-format"]
        stdout: StdioCollector {
            onStreamFinished: {
                const cleaned = text.trim().replace(/['"]/g, "");
                if (cleaned === "24h") {
                    root.use24Hour = true;
                } else if (cleaned === "12h") {
                    root.use24Hour = false;
                }
            }
        }
    }

    function toggleDesktopClock() {
        root.desktopClockVisible = !root.desktopClockVisible;
    }

    function toggleDesktopAntigravity() {
        root.desktopAntigravityVisible = !root.desktopAntigravityVisible;
    }

    function toggleDesktopPullRequests() {
        root.desktopPullRequestsVisible = !root.desktopPullRequestsVisible;
    }

    function toggleDesktopJira() {
        root.desktopJiraVisible = !root.desktopJiraVisible;
    }

    function toggleDesktopHabits() {
        root.desktopHabitsVisible = !root.desktopHabitsVisible;
    }

    function toggleDesktopHn() {
        root.desktopHnVisible = !root.desktopHnVisible;
    }

    function toggleDesktopFocus() {
        root.desktopFocusVisible = !root.desktopFocusVisible;
    }

    function toggleDesktopVisualizer() {
        root.desktopVisualizerVisible = !root.desktopVisualizerVisible;
    }

    function toggleWidgetsLocked() {
        root.widgetsLocked = !root.widgetsLocked;
    }

    function openDesktopMenu(mx, my) {
        root.closeAll();
        root.desktopContextMenuX = mx;
        root.desktopContextMenuY = my;
        root.desktopContextMenuOpen = true;
    }

    function closeDesktopMenu() {
        root.desktopContextMenuOpen = false;
    }

    function toggleControlCenter() {
        root.controlCenterOpen = !root.controlCenterOpen;
        if (root.controlCenterOpen) {
            root.antigravityPanelOpen = false;
            root.sessionDialogOpen = false;
            root.launcherOpen = false;
            root.dockerOpen = false;
            NetworkService.refresh();
        }
    }

    function toggleAntigravityPanel() {
        root.antigravityPanelOpen = !root.antigravityPanelOpen;
        if (root.antigravityPanelOpen) {
            root.sessionDialogOpen = false;
            root.launcherOpen = false;
            root.controlCenterOpen = false;
            root.dockerOpen = false;
        }
    }

    function toggleSessionDialog() {
        root.sessionDialogOpen = !root.sessionDialogOpen;
        if (root.sessionDialogOpen) {
            root.antigravityPanelOpen = false;
            root.launcherOpen = false;
            root.controlCenterOpen = false;
            root.dockerOpen = false;
        }
    }

    function toggleLauncher() {
        root.toggleOmnibar();
    }

    function toggleOmnibar() {
        if (root.omnibarOpen) {
            root.omnibarOpen = false;
        } else {
            root.closeAll();
            root.omnibarOpen = true;
        }
    }

    function toggleClipboard() {
        root.clipboardOpen = !root.clipboardOpen;
        if (root.clipboardOpen) {
            root.antigravityPanelOpen = false;
            root.sessionDialogOpen = false;
            root.controlCenterOpen = false;
            root.launcherOpen = false;
            root.wallpaperThemeDialogOpen = false;
            root.dockerOpen = false;
        }
    }

    function toggleWallpaperThemeDialog() {
        root.wallpaperThemeDialogOpen = !root.wallpaperThemeDialogOpen;
        if (root.wallpaperThemeDialogOpen) {
            root.antigravityPanelOpen = false;
            root.sessionDialogOpen = false;
            root.controlCenterOpen = false;
            root.launcherOpen = false;
            root.clipboardOpen = false;
            root.dockerOpen = false;
        }
    }

    function toggleDocker() {
        root.dockerOpen = !root.dockerOpen;
        if (root.dockerOpen) {
            root.antigravityPanelOpen = false;
            root.sessionDialogOpen = false;
            root.controlCenterOpen = false;
            root.launcherOpen = false;
            root.clipboardOpen = false;
            root.wallpaperThemeDialogOpen = false;
            root.runnerOpen = false;
        root.quakeOpen = false;
        root.fileManagerOpen = false;
        root.captureToolbarOpen = false;
        root.hyprTunerOpen = false;
        root.wallhavenOpen = false;
        root.workflowsOpen = false;
            root.windowSwitcherOpen = false;
            DockerService.refresh();
        }
    }

    function toggleRunner() {
        root.runnerOpen = !root.runnerOpen;
        if (root.runnerOpen) {
            root.antigravityPanelOpen = false;
            root.sessionDialogOpen = false;
            root.controlCenterOpen = false;
            root.launcherOpen = false;
            root.clipboardOpen = false;
            root.wallpaperThemeDialogOpen = false;
            root.dockerOpen = false;
            root.windowSwitcherOpen = false;
            TaskRunnerService.refresh();
        }
    }

    function toggleWindowSwitcher() {
        root.windowSwitcherOpen = !root.windowSwitcherOpen;
        if (root.windowSwitcherOpen) {
            root.antigravityPanelOpen = false;
            root.sessionDialogOpen = false;
            root.controlCenterOpen = false;
            root.launcherOpen = false;
            root.clipboardOpen = false;
            root.wallpaperThemeDialogOpen = false;
            root.dockerOpen = false;
            root.runnerOpen = false;
        root.quakeOpen = false;
        root.fileManagerOpen = false;
        root.captureToolbarOpen = false;
        root.hyprTunerOpen = false;
        root.wallhavenOpen = false;
        root.workflowsOpen = false;
            root.teamsOpen = false;
            WindowService.refresh();
        }
    }

    function toggleTeams() {
        root.teamsOpen = !root.teamsOpen;
        if (root.teamsOpen) {
            root.antigravityPanelOpen = false;
            root.sessionDialogOpen = false;
            root.controlCenterOpen = false;
            root.launcherOpen = false;
            root.clipboardOpen = false;
            root.wallpaperThemeDialogOpen = false;
            root.dockerOpen = false;
            root.runnerOpen = false;
        root.quakeOpen = false;
        root.fileManagerOpen = false;
            root.workflowsOpen = false;
            root.windowSwitcherOpen = false;
            root.systemMonitorOpen = false;
            TeamsService.refresh();
        }
    }

    function toggleSystemMonitor(initialTab) {
        if (root.systemMonitorOpen && (!initialTab || root.systemMonitorInitialTab === initialTab)) {
            root.systemMonitorOpen = false;
        } else {
            root.closeAll();
            if (initialTab) root.systemMonitorInitialTab = initialTab;
            root.systemMonitorOpen = true;
        }
    }

    function closeAll() {
        root.desktopContextMenuOpen = false;
        root.antigravityPanelOpen = false;
        root.sessionDialogOpen = false;
        root.launcherOpen = false;
        root.omnibarOpen = false;
        root.controlCenterOpen = false;
        root.clipboardOpen = false;
        root.wallpaperThemeDialogOpen = false;
        root.dockerOpen = false;
        root.runnerOpen = false;
        root.quakeOpen = false;
        root.fileManagerOpen = false;
        root.captureToolbarOpen = false;
        root.hyprTunerOpen = false;
        root.wallhavenOpen = false;
        root.workflowsOpen = false;
        root.windowSwitcherOpen = false;
        root.teamsOpen = false;
        root.systemMonitorOpen = false;
        root.mediaCardOpen = false;
        root.pieMenuOpen = false;
        root.displaySettingsOpen = false;
        root.shortcutsOpen = false;
    }

    function toggleDisplaySettings() {
        const next = !root.displaySettingsOpen;
        if (next) root.closeAll();
        root.displaySettingsOpen = next;
    }

    function toggleQuake() {
        const next = !root.quakeOpen;
        if (next) root.closeAll();
        root.quakeOpen = next;
    }

    function toggleFileManager() {
        const next = !root.fileManagerOpen;
        if (next) root.closeAll();
        root.fileManagerOpen = next;
    }

    function toggleCaptureToolbar() {
        const next = !root.captureToolbarOpen;
        if (next) root.closeAll();
        root.captureToolbarOpen = next;
    }

    function toggleHyprTuner() {
        const next = !root.hyprTunerOpen;
        if (next) root.closeAll();
        root.hyprTunerOpen = next;
    }

    function toggleWallhaven() {
        const next = !root.wallhavenOpen;
        if (next) root.closeAll();
        root.wallhavenOpen = next;
    }

    function toggleShortcuts() {
        const next = !root.shortcutsOpen;
        if (next) root.closeAll();
        root.shortcutsOpen = next;
    }

    function toggleWorkflows() {
        const next = !root.workflowsOpen;
        if (next) root.closeAll();
        root.workflowsOpen = next;
    }

    function togglePieMenu() {
        root.pieMenuOpen = !root.pieMenuOpen;
        if (root.pieMenuOpen) {
            root.antigravityPanelOpen = false;
            root.sessionDialogOpen = false;
            root.launcherOpen = false;
            root.omnibarOpen = false;
            root.controlCenterOpen = false;
            root.clipboardOpen = false;
            root.wallpaperThemeDialogOpen = false;
            root.dockerOpen = false;
            root.runnerOpen = false;
        root.quakeOpen = false;
        root.fileManagerOpen = false;
        root.captureToolbarOpen = false;
        root.hyprTunerOpen = false;
        root.wallhavenOpen = false;
        root.workflowsOpen = false;
            root.windowSwitcherOpen = false;
            root.teamsOpen = false;
            root.systemMonitorOpen = false;
            root.mediaCardOpen = false;
        }
    }

    function toggleMediaCard() {
        root.mediaCardOpen = !root.mediaCardOpen;
        if (root.mediaCardOpen) {
            root.antigravityPanelOpen = false;
            root.sessionDialogOpen = false;
            root.launcherOpen = false;
            root.omnibarOpen = false;
            root.controlCenterOpen = false;
            root.clipboardOpen = false;
        }
    }

    // Hyprland / CLI IPC Handlers
    IpcHandler {
        target: "plastic"
        function toggle(): void { root.togglePlasticMode(); }
        function enable(): void { root.setPlasticMode(true); }
        function disable(): void { root.setPlasticMode(false); }
        function status(): string { return root.plasticMode ? "enabled" : "disabled"; }
    }

    IpcHandler {
        target: "glass"
        function toggle(): void { root.togglePlasticMode(); }
        function enable(): void { root.setPlasticMode(true); }
        function disable(): void { root.setPlasticMode(false); }
        function status(): string { return root.plasticMode ? root.glassStyle : "disabled"; }
        function toggleStyle(): void { root.toggleGlassStyle(); }
        function style(val: string): void { root.setGlassStyle(val); }
        function getStyle(): string { return root.glassStyle; }
    }

    IpcHandler {
        target: "omnibar"
        function toggle(): void { root.toggleOmnibar(); }
        function show(): void { root.closeAll(); root.omnibarOpen = true; }
        function hide(): void { root.omnibarOpen = false; }
        function query(val: string): void { root.closeAll(); root.omnibarInitialQuery = val; root.omnibarOpen = true; }
    }

    IpcHandler {
        target: "pie"
        function toggle(): void { root.togglePieMenu(); }
        function show(): void { root.closeAll(); root.pieMenuOpen = true; }
        function hide(): void { root.pieMenuOpen = false; }
        function select(idx: int): void {
            root.closeAll();
            root.pieInitialSlice = idx;
            root.pieMenuOpen = true;
        }
    }

    IpcHandler {
        target: "antigravity"
        function toggle(): void { root.toggleAntigravityPanel(); }
        function show(): void { root.antigravityPanelOpen = true; }
        function hide(): void { root.antigravityPanelOpen = false; }
    }

    IpcHandler {
        target: "search"
        function toggle(): void { root.toggleOmnibar(); }
        function query(q: string): void {
            root.closeAll();
            root.omnibarInitialQuery = q;
            root.omnibarOpen = true;
        }
        function workspacesToggle(): void { root.toggleOmnibar(); }
        function keybindsToggle(): void { root.toggleOmnibar(); }
        function clipboardToggle(): void { root.toggleClipboard(); }
        function emojisToggle(): void {
            root.closeAll();
            root.omnibarInitialQuery = ":";
            root.omnibarOpen = true;
        }
    }

    IpcHandler {
        target: "clipboard"
        function toggle(): void { root.toggleClipboard(); }
        function show(): void { root.clipboardOpen = true; }
        function hide(): void { root.clipboardOpen = false; }
    }

    IpcHandler {
        target: "controlCenter"
        function toggle(): void { root.toggleControlCenter(); }
        function show(): void { root.controlCenterOpen = true; }
        function showTab(tab: string): void { root.controlCenterTab = tab; root.controlCenterOpen = true; }
        function hide(): void { root.controlCenterOpen = false; }
    }

    IpcHandler {
        target: "session"
        function toggle(): void { root.toggleSessionDialog(); }
    }

    IpcHandler {
        target: "sidebarLeft"
        function toggle(): void { root.toggleAntigravityPanel(); }
    }

    IpcHandler {
        target: "sidebarRight"
        function toggle(): void { root.toggleAntigravityPanel(); }
    }

    IpcHandler {
        target: "island"
        function toggle(): void { root.toggleAntigravityPanel(); }
    }

    IpcHandler {
        target: "media"
        function playPause(): void { MediaService.playPause(); }
        function next(): void { MediaService.next(); }
        function previous(): void { MediaService.previous(); }
    }

    IpcHandler {
        target: "mediacard"
        function toggle(): void { root.toggleMediaCard(); }
        function show(): void { root.mediaCardOpen = true; }
        function hide(): void { root.mediaCardOpen = false; }
    }

    IpcHandler {
        target: "workspacePreview"
        function openWs1(): void {
            root.hoveredWorkspace = 1;
            root.hoveredWorkspaceGlobalX = 80;
            root.workspacePreviewOpen = true;
            WindowService.refresh();
        }
        function openWs2(): void {
            root.hoveredWorkspace = 2;
            root.hoveredWorkspaceGlobalX = 100;
            root.workspacePreviewOpen = true;
            WindowService.refresh();
        }
        function close(): void {
            root.workspacePreviewOpen = false;
        }
    }

    IpcHandler {
        target: "clock"
        function toggle(): void { root.toggleDesktopClock(); }
        function show(): void { root.desktopClockVisible = true; }
        function hide(): void { root.desktopClockVisible = false; }
        function toggleFormat(): void { root.toggleTimeFormat(); }
        function set12(): void { root.use24Hour = false; }
        function set24(): void { root.use24Hour = true; }
    }

    IpcHandler {
        target: "antigravityWidget"
        function toggle(): void { root.toggleDesktopAntigravity(); }
        function show(): void { root.desktopAntigravityVisible = true; }
        function hide(): void { root.desktopAntigravityVisible = false; }
    }

    IpcHandler {
        target: "pullRequests"
        function toggle(): void { root.toggleDesktopPullRequests(); }
        function show(): void { root.desktopPullRequestsVisible = true; }
        function hide(): void { root.desktopPullRequestsVisible = false; }
        function refresh(): void { GithubService.refresh(true); }
    }

    IpcHandler {
        target: "jira"
        function toggle(): void { root.toggleDesktopJira(); }
        function show(): void { root.desktopJiraVisible = true; }
        function hide(): void { root.desktopJiraVisible = false; }
        function refresh(): void { JiraService.refresh(true); }
    }

    IpcHandler {
        target: "habits"
        function toggle(): void { root.toggleDesktopHabits(); }
        function show(): void { root.desktopHabitsVisible = true; }
        function hide(): void { root.desktopHabitsVisible = false; }
    }

    IpcHandler {
        target: "hackerNews"
        function toggle(): void { root.toggleDesktopHn(); }
        function show(): void { root.desktopHnVisible = true; }
        function hide(): void { root.desktopHnVisible = false; }
    }

    IpcHandler {
        target: "focus"
        function toggle(): void { root.toggleDesktopFocus(); }
        function show(): void { root.desktopFocusVisible = true; }
        function hide(): void { root.desktopFocusVisible = false; }
        function start(minutes: int): void { root.startFocusTimer((minutes > 0 ? minutes : 25) * 60, "Focus"); }
        function stop(): void { root.stopFocusTimer(); }
    }

    IpcHandler {
        target: "visualizer"
        function toggle(): void { root.toggleDesktopVisualizer(); }
        function show(): void { root.desktopVisualizerVisible = true; }
        function hide(): void { root.desktopVisualizerVisible = false; }
    }

    IpcHandler {
        target: "quake"
        function toggle(): void { root.toggleQuake(); }
        function show(): void { root.closeAll(); root.quakeOpen = true; }
        function hide(): void { root.quakeOpen = false; }
    }

    IpcHandler {
        target: "fileManager"
        function toggle(): void { root.toggleFileManager(); }
        function show(): void { root.closeAll(); root.fileManagerOpen = true; }
        function hide(): void { root.fileManagerOpen = false; }
        function open(dir: string): void { root.closeAll(); FileManagerService.navigate(dir); root.fileManagerOpen = true; }
    }

    IpcHandler {
        target: "capture"
        function toggle(): void { root.toggleCaptureToolbar(); }
        function show(): void { root.closeAll(); root.captureToolbarOpen = true; }
        function hide(): void { root.captureToolbarOpen = false; }
        function region(): void { CaptureService.trigger("region"); }
        function window(): void { CaptureService.trigger("window"); }
        function screen(): void { CaptureService.trigger("screen"); }
        function ocr(): void { CaptureService.trigger("ocr"); }
        function record(): void { CaptureService.trigger("recRegion"); }
        function recordScreen(): void { CaptureService.trigger("recScreen"); }
        function stop(): void { CaptureService.stopRecording(); }
    }

    IpcHandler {
        target: "tuner"
        function toggle(): void { root.toggleHyprTuner(); }
        function show(): void { root.closeAll(); root.hyprTunerOpen = true; }
        function hide(): void { root.hyprTunerOpen = false; }
        function preset(name: string): void { HyprlandTunerService.applyPreset(name); }
        function save(): void { HyprlandTunerService.save(); }
    }

    IpcHandler {
        target: "wallhaven"
        function toggle(): void { root.toggleWallhaven(); }
        function show(): void { root.closeAll(); root.wallhavenOpen = true; }
        function hide(): void { root.wallhavenOpen = false; }
    }

    IpcHandler {
        target: "depthClock"
        function toggle(): void { WallpaperService.toggleDepthClock(); }
        function on(): void { WallpaperService.depthClockEnabled = true; }
        function off(): void { WallpaperService.depthClockEnabled = false; }
    }

    IpcHandler {
        target: "agenda"
        function toggle(): void { root.clockShowCalendar = !root.clockShowCalendar; }
        function show(): void { root.clockShowCalendar = true; }
        function hide(): void { root.clockShowCalendar = false; }
        function refresh(): void { CalendarService.refresh(true); }
    }

    IpcHandler {
        target: "notifications"
        function toggleDnd(): void { NotificationService.toggleDnd(); }
        function dndOn(): void { if (!NotificationService.dnd) NotificationService.toggleDnd(); }
        function dndOff(): void { if (NotificationService.dnd) NotificationService.toggleDnd(); }
        function clear(): void { NotificationService.clearAll(); }
    }

    IpcHandler {
        target: "theme"
        function next(): void { Theme.nextTheme(); }
        function prev(): void { Theme.prevTheme(); }
        function set(name: string): void { Theme.setTheme(name); }
        function cycleToggle(): void { Theme.autoCycle = !Theme.autoCycle; }
        function cycleOn(): void { Theme.autoCycle = true; }
        function cycleOff(): void { Theme.autoCycle = false; }
        function fromWallpaper(): void { Theme.toggleFromWallpaper(WallpaperService.currentWallpaper); }
        function fromWallpaperToggle(): void { Theme.toggleFromWallpaper(WallpaperService.currentWallpaper); }
    }

    IpcHandler {
        target: "wallpaperTheme"
        function toggle(): void { root.toggleWallpaperThemeDialog(); }
        function show(): void { root.wallpaperThemeDialogOpen = true; }
        function hide(): void { root.wallpaperThemeDialogOpen = false; }
        function themes(): void {
            root.wallpaperThemeTab = "themes";
            root.wallpaperThemeDialogOpen = true;
        }
        function wallpapers(): void {
            root.wallpaperThemeTab = "wallpapers";
            root.wallpaperThemeDialogOpen = true;
        }
        function shaders(): void {
            root.wallpaperThemeTab = "shaders";
            root.wallpaperThemeDialogOpen = true;
        }
    }

    IpcHandler {
        target: "hyprshade"
        function toggle(name: string): void { HyprshadeService.toggle(name); }
        function on(name: string): void { HyprshadeService.setShader(name); }
        function off(): void { HyprshadeService.turnOff(); }
        function refresh(): void { HyprshadeService.refresh(); }
    }

    IpcHandler {
        target: "wallpaperSelector"
        function toggle(): void { root.toggleWallpaperThemeDialog(); }
        function show(): void { root.wallpaperThemeDialogOpen = true; }
        function hide(): void { root.wallpaperThemeDialogOpen = false; }
    }

    IpcHandler {
        target: "displaySettings"
        function toggle(): void { root.toggleDisplaySettings(); }
        function show(): void { root.closeAll(); root.displaySettingsOpen = true; }
        function hide(): void { root.displaySettingsOpen = false; }
        function identify(): void { DisplayService.identify(); }
    }

    IpcHandler {
        target: "shortcuts"
        function toggle(): void { root.toggleShortcuts(); }
        function show(): void { root.closeAll(); root.shortcutsOpen = true; }
        function hide(): void { root.shortcutsOpen = false; }
    }

    IpcHandler {
        target: "timer"
        function start(minutes: int): void { root.startFocusTimer(minutes * 60, "Focus"); }
        function stop(): void { root.stopFocusTimer(); }
    }

    IpcHandler {
        target: "wallpaper"
        function next(): void { WallpaperService.nextWallpaper(); }
        function prev(): void { WallpaperService.prevWallpaper(); }
        function set(path: string): void { WallpaperService.setWallpaper(path); }
        function mode(newMode: string): void { WallpaperService.setMode(newMode); }
        function themeMode(): void { WallpaperService.setMode("theme"); }
        function gradientMode(): void { WallpaperService.setMode("gradient"); }
        function toggleGradient(): void { WallpaperService.toggleGradient(); }
        function toggleParallax(): void { WallpaperService.toggleParallax(); }
        function transition(t: string): void { WallpaperService.setTransitionType(t); }
        function cycleTransition(): void { WallpaperService.cycleTransitionType(); }
        function autoSwitch(seconds: int): void { WallpaperService.setAutoSwitchSeconds(seconds); }
        function cycleAutoSwitch(): void { WallpaperService.cycleAutoSwitch(); }
        function atmosphere(mode: string): void { WallpaperService.setAtmosphereMode(mode); }
        function cycleAtmosphere(): void { WallpaperService.cycleAtmosphereMode(); }
    }

    IpcHandler {
        target: "docker"
        function toggle(): void { root.toggleDocker(); }
        function show(): void { root.closeAll(); root.dockerOpen = true; }
        function hide(): void { root.dockerOpen = false; }
    }

    IpcHandler {
        target: "teams"
        function toggle(): void { root.toggleTeams(); }
        function show(): void { root.closeAll(); root.teamsOpen = true; }
        function hide(): void { root.teamsOpen = false; }
        function refresh(): void { TeamsService.refresh(); }
        function renew(): void { TeamsService.renewSession(false); }
        function auth(): void { TeamsService.renewSession(true); }
    }

    IpcHandler {
        target: "runner"
        function toggle(): void { root.toggleRunner(); }
        function show(): void { root.closeAll(); root.runnerOpen = true; TaskRunnerService.refresh(); }
        function hide(): void { root.runnerOpen = false; }
    }

    IpcHandler {
        target: "workflows"
        function toggle(): void { root.toggleWorkflows(); }
        function show(): void { root.closeAll(); root.workflowsOpen = true; }
        function hide(): void { root.workflowsOpen = false; }
        function run(name: string): void { WorkflowService.runWorkflowByName(name); }
    }

    IpcHandler {
        target: "windowSwitcher"
        function toggle(): void { root.toggleWindowSwitcher(); }
        function show(): void { root.closeAll(); root.windowSwitcherOpen = true; WindowService.refresh(); }
        function hide(): void { root.windowSwitcherOpen = false; }
    }

    IpcHandler {
        target: "liteMode"
        function toggle(): void { root.toggleLiteMode(); }
        function enable(): void { if (!root.liteMode) root.toggleLiteMode(); }
        function disable(): void { if (root.liteMode) root.toggleLiteMode(); }
        function status(): string { return root.liteMode ? "enabled" : "disabled"; }
    }

    IpcHandler {
        target: "systemMonitor"
        function toggle(): void { root.toggleSystemMonitor("ram"); }
        function cpu(): void { root.toggleSystemMonitor("cpu"); }
        function ram(): void { root.toggleSystemMonitor("ram"); }
        function swap(): void { root.toggleSystemMonitor("swap"); }
        function groups(): void { root.toggleSystemMonitor("groups"); }
        function show(): void { root.closeAll(); root.systemMonitorOpen = true; }
        function hide(): void { root.systemMonitorOpen = false; }
    }

    IpcHandler {
        target: "brightness"
        function up(): void { BrightnessService.increase(); }
        function down(): void { BrightnessService.decrease(); }
        function refresh(): void { BrightnessService.refresh(); }
        function set(val: string): void { BrightnessService.setPercent(parseInt(val)); }
    }

    IpcHandler {
        target: "osd"
        function volume(val: string): void { OsdService.showVolume(parseFloat(val), false); }
        function brightness(val: string): void { OsdService.showBrightness(parseInt(val)); }
    }

    IpcHandler {
        target: "font"
        function cupertino(): void { root.fontPreset = "cupertino"; Theme.fontPreset = "cupertino"; }
        function nordic(): void { root.fontPreset = "nordic"; Theme.fontPreset = "nordic"; }
        function google(): void { root.fontPreset = "google"; Theme.fontPreset = "google"; }
        function set(name: string): void { root.fontPreset = name; Theme.fontPreset = name; }
        function next(): void {
            const list = ["cupertino", "nordic", "google"];
            const idx = list.indexOf(root.fontPreset);
            const nxt = list[(idx + 1) % list.length];
            root.fontPreset = nxt;
            Theme.fontPreset = nxt;
        }
    }

    IpcHandler {
        target: "widgets"
        function reset(): void { root.resetWidgetPositions(); }
    }
}
