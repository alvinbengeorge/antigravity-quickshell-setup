pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import "../theme"

Singleton {
    id: root

    property string wallpaperDir: Quickshell.env("HOME") + "/Pictures/Wallpapers"
    property var wallpapers: []
    property int currentIndex: 0
    property string manualWallpaper: ""
    property string mode: "theme" // "theme", "manual", "gradient"
    property string fitMode: "fit" // "fit", "fill", "stretch"
    property real dimOpacity: 0.22 // subtle dark scrim for contrast
    property bool parallaxEnabled: true
    property real parallaxStrength: 1.0
    property string transitionType: "ink" // "ripple", "wipe", "zoom", "burn", "fade", "ink"
    property int autoSwitchSeconds: 0 // 0 = OFF, 30, 60, 300, 600, 900
    property string atmosphereMode: "off" // "off", "aurora", "rain", "motes"
    property bool mediaArtOverride: false
    property bool depthClockEnabled: false
    property string depthMaskPath: ""
    property string depthEngine: ""
    property bool depthBusy: false
    property bool liteModeActive: false
    readonly property bool parallaxActive: parallaxEnabled && !liteModeActive

    readonly property int activeWsId: Math.max(1, Math.min(9, Hyprland.focusedWorkspace?.id ?? 1))
    readonly property real wsNormX: (activeWsId - 5) / 4.0
    readonly property real wsNormY: (((activeWsId - 1) % 3) - 1) * 0.35
    property real cursorNormX: 0.0
    property real cursorNormY: 0.0

    property real animParallaxX: parallaxActive ? (wsNormX * 0.72 + cursorNormX * 0.28) * parallaxStrength : 0.0
    property real animParallaxY: parallaxActive ? (wsNormY * 0.65 + cursorNormY * 0.35) * parallaxStrength : 0.0

    Behavior on animParallaxX {
        SpringAnimation { spring: 2.6; damping: 0.42; epsilon: 0.001 }
    }
    Behavior on animParallaxY {
        SpringAnimation { spring: 2.6; damping: 0.42; epsilon: 0.001 }
    }

    property bool isLoaded: false

    readonly property int qmlFillMode: {
        if (root.fitMode === "fill") return Image.PreserveAspectCrop;
        if (root.fitMode === "stretch") return Image.Stretch;
        return Image.PreserveAspectFit;
    }

    property string stateDir: Quickshell.env("HOME") + "/.local/state/quickshell/user"
    property string stateFile: stateDir + "/antigravity-wallpaper.json"

    Timer {
        id: wpWriteTimer
        interval: 50
        repeat: false
        onTriggered: {
            wpFileView.writeAdapter();
        }
    }

    FileView {
        id: wpFileView
        path: root.stateFile

        watchChanges: false
        onAdapterUpdated: wpWriteTimer.restart()
        onLoaded: {
            if (wpAdapter.mode) {
                root.mode = wpAdapter.mode;
            }
            if (wpAdapter.manualWallpaper) {
                root.manualWallpaper = wpAdapter.manualWallpaper;
            }
            if (wpAdapter.fitMode) {
                root.fitMode = wpAdapter.fitMode;
            }
            if (wpAdapter.parallaxEnabled !== undefined) {
                root.parallaxEnabled = wpAdapter.parallaxEnabled;
            }
            if (wpAdapter.parallaxStrength !== undefined) {
                root.parallaxStrength = wpAdapter.parallaxStrength;
            }
            if (wpAdapter.transitionType) {
                root.transitionType = wpAdapter.transitionType;
            }
            if (wpAdapter.autoSwitchSeconds !== undefined) {
                root.autoSwitchSeconds = wpAdapter.autoSwitchSeconds;
            }
            if (wpAdapter.atmosphereMode) {
                root.atmosphereMode = wpAdapter.atmosphereMode;
            }
            if (wpAdapter.mediaArtOverride !== undefined) {
                root.mediaArtOverride = wpAdapter.mediaArtOverride;
            }
            if (wpAdapter.depthClockEnabled !== undefined) {
                root.depthClockEnabled = wpAdapter.depthClockEnabled;
            }
            root.isLoaded = true;
            if (root.depthClockEnabled) {
                Qt.callLater(refreshDepthMask);
            }
        }
        onLoadFailed: error => {
            root.isLoaded = true;
            wpAdapter.mode = root.mode;
            wpAdapter.manualWallpaper = root.manualWallpaper;
            wpAdapter.fitMode = root.fitMode;
            wpAdapter.parallaxEnabled = root.parallaxEnabled;
            wpAdapter.parallaxStrength = root.parallaxStrength;
            wpAdapter.transitionType = root.transitionType;
            wpAdapter.autoSwitchSeconds = root.autoSwitchSeconds;
            wpAdapter.atmosphereMode = root.atmosphereMode;
            wpAdapter.mediaArtOverride = root.mediaArtOverride;
            wpAdapter.depthClockEnabled = root.depthClockEnabled;
            wpWriteTimer.restart();
        }

        adapter: JsonAdapter {
            id: wpAdapter
            property string mode: "theme"
            property string manualWallpaper: ""
            property string fitMode: "fit"
            property bool parallaxEnabled: true
            property real parallaxStrength: 1.0
            property string transitionType: "ripple"
            property int autoSwitchSeconds: 0
            property string atmosphereMode: "off"
            property bool mediaArtOverride: false
            property bool depthClockEnabled: false
        }
    }

    function saveState() {
        if (!root.isLoaded) return;
        wpAdapter.mode = root.mode;
        wpAdapter.manualWallpaper = root.manualWallpaper;
        wpAdapter.fitMode = root.fitMode;
        wpAdapter.parallaxEnabled = root.parallaxEnabled;
        wpAdapter.parallaxStrength = root.parallaxStrength;
        wpAdapter.transitionType = root.transitionType;
        wpAdapter.autoSwitchSeconds = root.autoSwitchSeconds;
        wpAdapter.atmosphereMode = root.atmosphereMode;
        wpAdapter.mediaArtOverride = root.mediaArtOverride;
        wpAdapter.depthClockEnabled = root.depthClockEnabled;
        wpWriteTimer.restart();
    }

    onModeChanged: saveState()
    onManualWallpaperChanged: saveState()
    onParallaxEnabledChanged: saveState()
    onParallaxStrengthChanged: saveState()
    onTransitionTypeChanged: saveState()
    onAutoSwitchSecondsChanged: saveState()
    onAtmosphereModeChanged: saveState()
    onMediaArtOverrideChanged: saveState()
    onDepthClockEnabledChanged: {
        saveState();
        if (root.depthClockEnabled) Qt.callLater(refreshDepthMask);
    }
    onFitModeChanged: {
        saveState();
        Qt.callLater(refreshLumaGrid);
    }

    onCurrentWallpaperChanged: {
        if (Theme.fromWallpaperActive && !Theme.fromMediaArtActive && root.currentWallpaper.length > 0) {
            Theme.extractTemporaryWallpaperTheme(root.currentWallpaper);
        }
        Theme.syncHyprlock();
        Qt.callLater(refreshLumaGrid);
        // Clear stale cutout immediately so old wallpaper foreground never ghosts onto the new one
        root.depthMaskPath = "";
        if (root.depthClockEnabled) Qt.callLater(refreshDepthMask);
    }

    function toggleDepthClock() {
        root.depthClockEnabled = !root.depthClockEnabled;
    }

    function refreshDepthMask() {
        const wp = root.currentWallpaper;
        root.depthMaskPath = "";
        if (!root.depthClockEnabled || !wp || wp.length === 0) {
            return;
        }
        depthProc.running = false;
        root.depthBusy = true;
        depthProc.command = [
            "bash", "-c",
            "PY=\"$HOME/.local/share/quickshell/depth-venv/bin/python\"; [ -x \"$PY\" ] || PY=\"python3\"; exec \"$PY\" \"$1\" \"$2\"",
            "_",
            Quickshell.env("HOME") + "/.config/quickshell/antigravity/scripts/generate_depth_mask.py",
            wp
        ];
        depthProc.running = true;
    }

    Process {
        id: depthProc
        running: false
        stdout: StdioCollector { id: depthOut }
        onExited: exitCode => {
            root.depthBusy = false;
            if (exitCode !== 0) return;
            try {
                const res = JSON.parse(depthOut.text.trim());
                if (res && res.path) {
                    root.depthMaskPath = res.path;
                    root.depthEngine = res.engine || "";
                }
            } catch (e) {}
        }
    }

    readonly property bool showingMediaArt: root.mediaArtOverride && MediaService.hasMedia && MediaService.trackArtLocalPath.length > 0
    readonly property bool showingGradient: !root.showingMediaArt && root.mode === "gradient"

    readonly property string currentWallpaper: {
        if (root.showingMediaArt) {
            return MediaService.trackArtLocalPath;
        }
        if (root.mode === "theme") {
            return Theme.currentWallpaper;
        } else if (root.mode === "manual") {
            return root.manualWallpaper;
        }
        return "";
    }

    function toggleMediaArtOverride() {
        root.mediaArtOverride = !root.mediaArtOverride;
    }

    readonly property string currentFileName: {
        const full = root.currentWallpaper;
        if (!full || full.length === 0) return "Procedural Gradient";
        const parts = full.split("/");
        return parts[parts.length - 1];
    }

    function setMode(newMode) {
        if (newMode === "theme" || newMode === "manual" || newMode === "gradient") {
            if (root.mode !== "gradient" && newMode === "gradient") {
                root.previousMode = root.mode;
            }
            root.mode = newMode;
        }
    }

    function setFitMode(newFitMode) {
        if (newFitMode === "fit" || newFitMode === "fill" || newFitMode === "stretch") {
            root.fitMode = newFitMode;
        }
    }

    function toggleParallax() {
        root.parallaxEnabled = !root.parallaxEnabled;
    }

    function setTransitionType(t) {
        if (["ripple", "wipe", "zoom", "burn", "fade", "ink"].includes(t)) {
            root.transitionType = t;
        }
    }

    function cycleTransitionType() {
        const types = ["ripple", "wipe", "zoom", "burn", "fade", "ink"];
        const idx = types.indexOf(root.transitionType || "ripple");
        root.transitionType = types[(idx + 1) % types.length];
    }

    function setAutoSwitchSeconds(sec) {
        const allowed = [0, 30, 60, 300, 600, 900];
        if (allowed.includes(sec)) {
            root.autoSwitchSeconds = sec;
        }
    }

    function cycleAutoSwitch() {
        const allowed = [0, 30, 60, 300, 600, 900];
        const idx = allowed.indexOf(root.autoSwitchSeconds);
        root.autoSwitchSeconds = allowed[(idx + 1) % allowed.length];
    }

    function setAtmosphereMode(m) {
        if (["off", "aurora", "rain", "motes"].includes(m)) {
            root.atmosphereMode = m;
        }
    }

    function cycleAtmosphereMode() {
        const modes = ["off", "aurora", "rain", "motes"];
        const idx = modes.indexOf(root.atmosphereMode || "off");
        root.atmosphereMode = modes[(idx + 1) % modes.length];
    }

    Timer {
        id: autoSwitchTimer
        interval: Math.max(1000, root.autoSwitchSeconds * 1000)
        running: root.autoSwitchSeconds > 0 && (root.wallpapers || []).length > 1
        repeat: true
        onTriggered: root.nextWallpaper()
    }

    property string previousMode: "manual"

    function toggleGradient() {
        if (root.mode === "gradient") {
            root.mode = (root.previousMode && root.previousMode !== "gradient") ? root.previousMode : "manual";
        } else {
            root.previousMode = (root.mode !== "gradient") ? root.mode : "manual";
            root.mode = "gradient";
        }
    }

    function setWallpaper(path) {
        root.manualWallpaper = path;
        root.previousMode = "manual";
        root.mode = "manual";
        if (autoSwitchTimer.running) autoSwitchTimer.restart();
    }

    function nextWallpaper() {
        if (root.wallpapers.length === 0) return;
        const curIdx = root.wallpapers.indexOf(root.currentFileName);
        if (curIdx >= 0) root.currentIndex = curIdx;
        root.currentIndex = (root.currentIndex + 1) % root.wallpapers.length;
        root.manualWallpaper = root.wallpaperDir + "/" + root.wallpapers[root.currentIndex];
        root.mode = "manual";
        if (autoSwitchTimer.running) autoSwitchTimer.restart();
    }

    function prevWallpaper() {
        if (root.wallpapers.length === 0) return;
        const curIdx = root.wallpapers.indexOf(root.currentFileName);
        if (curIdx >= 0) root.currentIndex = curIdx;
        root.currentIndex = (root.currentIndex - 1 + root.wallpapers.length) % root.wallpapers.length;
        root.manualWallpaper = root.wallpaperDir + "/" + root.wallpapers[root.currentIndex];
        root.mode = "manual";
        if (autoSwitchTimer.running) autoSwitchTimer.restart();
    }

    property var lumaGrid: []
    readonly property int lumaCols: 32
    readonly property int lumaRows: 18

    function refreshLumaGrid() {
        const wp = root.currentWallpaper;
        if (!wp || wp.length === 0) {
            root.lumaGrid = [];
            return;
        }
        lumaProbeProc.running = false;
        lumaProbeProc.command = [
            "python3", "-c",
            "import json, sys; from PIL import Image, ImageOps\n" +
            "p, mode = sys.argv[1], sys.argv[2]\n" +
            "im = ImageOps.exif_transpose(Image.open(p)).convert('RGB')\n" +
            "if mode == 'fill': g = ImageOps.fit(im, (32, 18), method=Image.Resampling.BILINEAR)\n" +
            "elif mode == 'stretch': g = im.resize((32, 18), Image.Resampling.BILINEAR)\n" +
            "else: g = ImageOps.pad(im, (32, 18), method=Image.Resampling.BILINEAR, color=(0, 0, 0))\n" +
            "px = g.getdata()\n" +
            "print(json.dumps([round((0.2126*r + 0.7152*g_ + 0.0722*b)/255.0, 3) for r, g_, b in px]))",
            wp,
            root.fitMode || "fit"
        ];
        lumaProbeProc.running = true;
    }

    function sampleRegionLuma(rx, ry, rw, rh, screenW, screenH) {
        if (!root.lumaGrid || root.lumaGrid.length < root.lumaCols * root.lumaRows) return 0.25;
        const sw = Math.max(1, screenW || 1920);
        const sh = Math.max(1, screenH || 1080);
        const c0 = Math.max(0, Math.min(root.lumaCols - 1, Math.floor((rx / sw) * root.lumaCols)));
        const c1 = Math.max(c0, Math.min(root.lumaCols - 1, Math.floor(((rx + rw) / sw) * root.lumaCols)));
        const r0 = Math.max(0, Math.min(root.lumaRows - 1, Math.floor((ry / sh) * root.lumaRows)));
        const r1 = Math.max(r0, Math.min(root.lumaRows - 1, Math.floor(((ry + rh) / sh) * root.lumaRows)));
        let sum = 0;
        let cnt = 0;
        for (let r = r0; r <= r1; r++) {
            for (let c = c0; c <= c1; c++) {
                sum += root.lumaGrid[r * root.lumaCols + c];
                cnt++;
            }
        }
        return cnt > 0 ? (sum / cnt) : 0.25;
    }

    Process {
        id: lumaProbeProc
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const arr = JSON.parse(text.trim());
                    if (Array.isArray(arr) && arr.length >= 576) {
                        root.lumaGrid = arr;
                    }
                } catch(e) {}
            }
        }
    }

    function refreshWallpapers() {
        scanProc.running = false;
        scanProc.running = true;
    }

    // Auto-discover wallpapers from ~/Pictures/Wallpapers
    Process {
        id: scanProc
        running: true
        command: [Quickshell.env("HOME") + "/Desktop/personal/custom_quickshell/bin/wallpaper_helper"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const list = JSON.parse(text.trim());
                    if (Array.isArray(list) && list.length > 0) {
                        root.wallpapers = list;
                    }
                } catch(e) {}
            }
        }
    }
}
