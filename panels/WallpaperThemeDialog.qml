import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import Quickshell
import Quickshell.Wayland
import "../theme"
import "../services"
import "../components"

PanelWindow {
    id: root

    visible: ShellState.wallpaperThemeDialogOpen
    color: "transparent"

    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }

    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.namespace: "quickshell:wallpapertheme"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: ShellState.wallpaperThemeDialogOpen ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

    // 0 = Top Settings Pill Bar | 1 = Wallpapers | 2 = Themes | 3 = Shaders | 4 = Styles | 5 = Fonts | 6 = FX | 7 = Auto Switch
    property int activeFloor: 1
    property int settingIndex: 0
    property int wallpaperIndex: 0
    property int themeIndex: 0
    property int shaderIndex: 0
    property int styleIndex: 0
    property int fontIndex: 0
    property int fxIndex: 0
    property int autoIndex: 0

    readonly property var styleItems: [
        { id: "flat",       label: "Flat",     shortLbl: "FLT", desc: "Minimal crisp solid surfaces",      icon: "square",   accent: Theme.accentSky },
        { id: "plastic",    label: "Plastic",  shortLbl: "PLS", desc: "Glossy shader sheen & depth",       icon: "layers",   accent: Theme.accentCyan },
        { id: "appleGlass", label: "Glass",    shortLbl: "GLS", desc: "Refractive frosted liquid glass",   icon: "sparkles", accent: Theme.accentViolet },
        { id: "material",   label: "Material", shortLbl: "M3",  desc: "Pixel tonal shapes & containers",   icon: "circle",   accent: Theme.accentEmerald }
    ]

    readonly property var fontItems: [
        { id: "cupertino", label: "Cupertino", shortLbl: "SF",  desc: "SF Pro Display + JetBrains Mono", accent: Theme.accentCyan },
        { id: "nordic",    label: "Nordic",    shortLbl: "NRD", desc: "Clean geometric Nordic pairing",  accent: Theme.accentSky },
        { id: "material",  label: "Material",  shortLbl: "GOO", desc: "Google Sans + Adwaita Mono",      accent: Theme.accentEmerald }
    ]

    readonly property var fxItems: [
        { id: "ink",    label: "Liquid Ink", shortLbl: "INK", desc: "Domain-warped ink bleed reveal",   accent: Theme.accentCyan },
        { id: "ripple", label: "Ripple",     shortLbl: "RIP", desc: "Radial wave distortion from center", accent: Theme.accentSky },
        { id: "wipe",   label: "Wipe",       shortLbl: "WIP", desc: "Diagonal soft luminous sweep",     accent: Theme.accentViolet },
        { id: "zoom",   label: "Zoom",       shortLbl: "ZOM", desc: "Smooth zoom-blur crossfade",       accent: Theme.accentAmber },
        { id: "burn",   label: "Burn",       shortLbl: "BRN", desc: "Organic noise ember dissolve",     accent: Theme.accentRose },
        { id: "fade",   label: "Fade",       shortLbl: "FAD", desc: "Minimal classic crossfade",        accent: Theme.accentEmerald }
    ]

    readonly property var autoItems: [
        { sec: 0,   label: "Auto Off",  shortLbl: "OFF", desc: "Switch wallpapers manually",         accent: Theme.accentRose },
        { sec: 30,  label: "30 Secs",   shortLbl: "30s", desc: "Fast showcase rotation",             accent: Theme.accentCyan },
        { sec: 60,  label: "1 Minute",  shortLbl: "1m",  desc: "Fresh vibe every minute",            accent: Theme.accentSky },
        { sec: 300, label: "5 Minutes", shortLbl: "5m",  desc: "Relaxed background cycling",         accent: Theme.accentEmerald },
        { sec: 600, label: "10 Mins",   shortLbl: "10m", desc: "Balanced focus rotation",            accent: Theme.accentViolet },
        { sec: 900, label: "15 Mins",   shortLbl: "15m", desc: "Subtle slow gallery cycle",          accent: Theme.accentAmber }
    ]

    readonly property var shaderItems: {
        const list = ["off"];
        const s = HyprshadeService.shaders || [];
        for (let i = 0; i < s.length; i++) list.push(s[i]);
        return list;
    }

    function syncIndicesFromState() {
        // Sync wallpaper index
        const wps = WallpaperService.wallpapers || [];
        const curWp = WallpaperService.currentWallpaper || "";
        const curName = curWp.split("/").pop();
        let wpIdx = wps.indexOf(curWp);
        if (wpIdx === -1) wpIdx = wps.indexOf(curName);
        if (wpIdx !== -1) wallpaperIndex = wpIdx;
        else if (wallpaperIndex >= wps.length) wallpaperIndex = 0;

        // Sync theme index
        const tks = Theme.themeKeys || [];
        const tIdx = tks.indexOf(Theme.currentThemeKey);
        if (tIdx !== -1) themeIndex = tIdx;
        else if (themeIndex >= tks.length) themeIndex = 0;

        // Sync shader index
        const curShader = HyprshadeService.activeShader || "";
        if (!curShader) {
            shaderIndex = 0;
        } else {
            const sIdx = shaderItems.indexOf(curShader);
            shaderIndex = sIdx !== -1 ? sIdx : 0;
        }

        // Sync style, font, FX, auto-switch indices
        const curStyle = !ShellState.plasticMode ? "flat" : (ShellState.glassStyle || "plastic");
        const stIdx = styleItems.findIndex(x => x.id === curStyle);
        styleIndex = stIdx !== -1 ? stIdx : 0;

        const fnIdx = fontItems.findIndex(x => x.id === (ShellState.fontPreset || "cupertino"));
        fontIndex = fnIdx !== -1 ? fnIdx : 0;

        const fxIdx = fxItems.findIndex(x => x.id === (WallpaperService.transitionType || "ink"));
        fxIndex = fxIdx !== -1 ? fxIdx : 0;

        const auIdx = autoItems.findIndex(x => x.sec === (WallpaperService.autoSwitchSeconds || 0));
        autoIndex = auIdx !== -1 ? auIdx : 0;
    }

    function applyStyleItem(id) {
        if (id === "flat") {
            ShellState.setPlasticMode(false);
        } else {
            ShellState.setPlasticMode(true);
            ShellState.setGlassStyle(id);
        }
    }

    onVisibleChanged: {
        if (visible) {
            HyprshadeService.refresh();
            if (ShellState.wallpaperThemeTab === "themes") activeFloor = 2;
            else if (ShellState.wallpaperThemeTab === "shaders") activeFloor = 3;
            else activeFloor = 1;
            syncIndicesFromState();
            stageFocus.forceActiveFocus();
        }
    }

    function cycleFitMode() {
        const modes = ["fit", "fill", "stretch"];
        const cur = WallpaperService.fitMode || "fit";
        const idx = modes.indexOf(cur);
        WallpaperService.setFitMode(modes[(idx + 1) % modes.length]);
    }

    function cycleFontPreset() {
        const presets = ["cupertino", "nordic", "material"];
        const cur = ShellState.fontPreset || "cupertino";
        const idx = presets.indexOf(cur);
        const next = presets[(idx + 1) % presets.length];
        ShellState.fontPreset = next;
        Theme.fontPreset = next;
    }

    function fontLabel(id) {
        if (id === "nordic") return "Nordic";
        if (id === "material") return "Material";
        return "Cupertino";
    }

    function fitLabel(id) {
        if (id === "fill") return "Fill";
        if (id === "stretch") return "Stretch";
        return "Fit";
    }

    function transitionLabel(t) {
        if (t === "wipe") return "Wipe";
        if (t === "zoom") return "Zoom";
        if (t === "burn") return "Burn";
        if (t === "fade") return "Fade";
        if (t === "ink") return "Liquid Ink";
        return "Ripple";
    }

    function autoSwitchLabel(sec) {
        if (sec === 30) return "30s";
        if (sec === 60) return "1m";
        if (sec === 300) return "5m";
        if (sec === 600) return "10m";
        if (sec === 900) return "15m";
        return "OFF";
    }

    function activateCurrentFloorItem() {
        if (activeFloor === 0) {
            if (settingIndex === 0) Theme.toggleFromWallpaper(WallpaperService.currentWallpaper);
            else if (settingIndex === 1) Theme.toggleFromMediaArt(MediaService.trackArtLocalPath);
            else if (settingIndex === 2) WallpaperService.toggleMediaArtOverride();
            else if (settingIndex === 3) WallpaperService.toggleGradient();
            else if (settingIndex === 4) cycleFitMode();
            else if (settingIndex === 5) WallpaperService.toggleParallax();
            else if (settingIndex === 6) WallpaperService.toggleDepthClock();
            else if (settingIndex === 7) ShellState.toggleWallhaven();
        } else if (activeFloor === 1) {
            const wps = WallpaperService.wallpapers || [];
            if (wps.length > 0 && wallpaperIndex >= 0 && wallpaperIndex < wps.length) {
                const entry = wps[wallpaperIndex];
                const fullPath = entry.indexOf("/") === 0 ? entry : (WallpaperService.wallpaperDir + "/" + entry);
                WallpaperService.setWallpaper(fullPath);
            }
        } else if (activeFloor === 2) {
            const tks = Theme.themeKeys || [];
            if (tks.length > 0 && themeIndex >= 0 && themeIndex < tks.length) {
                Theme.setTheme(tks[themeIndex]);
            }
        } else if (activeFloor === 3) {
            const sh = shaderItems;
            if (sh.length > 0 && shaderIndex >= 0 && shaderIndex < sh.length) {
                if (sh[shaderIndex] === "off") HyprshadeService.turnOff();
                else HyprshadeService.setShader(sh[shaderIndex]);
            }
        } else if (activeFloor === 4) {
            applyStyleItem(styleItems[styleIndex].id);
        } else if (activeFloor === 5) {
            const fId = fontItems[fontIndex].id;
            ShellState.fontPreset = fId;
            Theme.fontPreset = fId;
        } else if (activeFloor === 6) {
            WallpaperService.setTransitionType(fxItems[fxIndex].id);
        } else if (activeFloor === 7) {
            WallpaperService.setAutoSwitchSeconds(autoItems[autoIndex].sec);
        }
    }

    function moveHorizontal(delta) {
        if (activeFloor === 0) {
            settingIndex = (settingIndex + delta + 8) % 8;
        } else if (activeFloor === 1) {
            const len = (WallpaperService.wallpapers || []).length;
            if (len > 0) wallpaperIndex = (wallpaperIndex + delta + len) % len;
        } else if (activeFloor === 2) {
            const len = (Theme.themeKeys || []).length;
            if (len > 0) themeIndex = (themeIndex + delta + len) % len;
        } else if (activeFloor === 3) {
            const len = shaderItems.length;
            if (len > 0) shaderIndex = (shaderIndex + delta + len) % len;
        } else if (activeFloor === 4) {
            styleIndex = (styleIndex + delta + styleItems.length) % styleItems.length;
        } else if (activeFloor === 5) {
            fontIndex = (fontIndex + delta + fontItems.length) % fontItems.length;
        } else if (activeFloor === 6) {
            fxIndex = (fxIndex + delta + fxItems.length) % fxItems.length;
        } else if (activeFloor === 7) {
            autoIndex = (autoIndex + delta + autoItems.length) % autoItems.length;
        }
    }

    function moveFloor(delta) {
        activeFloor = Math.max(0, Math.min(7, activeFloor + delta));
        Qt.callLater(() => {
            if (!stageScroll) return;
            const maxY = Math.max(0, stageScroll.contentHeight - stageScroll.height);
            if (activeFloor <= 1) stageScroll.contentY = 0;
            else if (activeFloor >= 6) stageScroll.contentY = maxY;
            else {
                const ratio = (activeFloor - 1) / 6.0;
                stageScroll.contentY = Math.round(maxY * ratio);
            }
        });
    }

    // Backdrop click
    MouseArea {
        anchors.fill: parent
        onClicked: ShellState.wallpaperThemeDialogOpen = false

        Rectangle {
            anchors.fill: parent
            color: "#000000"
            opacity: root.visible ? 0.58 : 0.0
            Behavior on opacity { NumberAnimation { duration: 160 } }
        }
    }

    // ── Fullscreen Floating 4-Floor Coverflow Stage ─────────────────────────
    Item {
        id: stageFocus
        anchors.fill: parent
        focus: true

        Keys.onEscapePressed: ShellState.wallpaperThemeDialogOpen = false
        Keys.onUpPressed: root.moveFloor(-1)
        Keys.onDownPressed: root.moveFloor(1)
        Keys.onLeftPressed: root.moveHorizontal(-1)
        Keys.onRightPressed: root.moveHorizontal(1)
        Keys.onReturnPressed: root.activateCurrentFloorItem()
        Keys.onSpacePressed: root.activateCurrentFloorItem()

        Flickable {
            id: stageScroll
            anchors.centerIn: parent
            width: Math.min(parent.width - 80, 1180)
            height: Math.min(parent.height - 48, floorCol.implicitHeight)
            contentWidth: width
            contentHeight: floorCol.implicitHeight
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            Behavior on contentY { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }

        ColumnLayout {
            id: floorCol
            width: stageScroll.width
            spacing: 14

            // ════════════════════════════════════════════════════════════════
            // FLOOR 0: Floating Top Settings Pill Bar
            // ════════════════════════════════════════════════════════════════
            Rectangle {
                id: floor0Bar
                Layout.alignment: Qt.AlignHCenter
                height: 46
                radius: 23
                implicitWidth: Math.min(parent.width, floor0Row.implicitWidth + 24)
                color: ShellState.glassEnabled ? Qt.rgba(Theme.bgBase.r, Theme.bgBase.g, Theme.bgBase.b, 0.68) : Theme.bgModal
                border.color: root.activeFloor === 0 ? Qt.rgba(1, 1, 1, 0.78) : Qt.rgba(1, 1, 1, 0.16)
                border.width: root.activeFloor === 0 ? 1.8 : 1
                opacity: root.activeFloor === 0 ? 1.0 : 0.78
                Behavior on opacity { NumberAnimation { duration: 150 } }

                LiquidGlassSurface {
                    radius: 23
                    visible: ShellState.glassEnabled
                    accentColor: Theme.accentSky
                    showShadow: true
                }

                RowLayout {
                    id: floor0Row
                    anchors.centerIn: parent
                    spacing: 8

                    Text {
                        text: "󰸉"
                        font.family: Theme.fontMono
                        font.pixelSize: 15
                        color: Theme.accentAmber
                        Layout.leftMargin: 4
                    }

                    Repeater {
                        model: [
                            {
                                idx: 0,
                                label: Theme.fromWallpaperActive ? "From WP: ON" : "From WP: OFF",
                                active: Theme.fromWallpaperActive,
                                accent: Theme.accentViolet
                            },
                            {
                                idx: 1,
                                label: Theme.fromMediaArtActive ? "From Art: ON" : "From Art: OFF",
                                active: Theme.fromMediaArtActive,
                                accent: Theme.accentEmerald
                            },
                            {
                                idx: 2,
                                label: WallpaperService.mediaArtOverride ? "Art WP: ON" : "Art WP: OFF",
                                active: WallpaperService.mediaArtOverride,
                                accent: Theme.accentRose
                            },
                            {
                                idx: 3,
                                label: WallpaperService.mode === "gradient" ? "Gradient: ON" : "Gradient: OFF",
                                active: WallpaperService.mode === "gradient",
                                accent: Theme.accentCyan
                            },
                            {
                                idx: 4,
                                label: `Fit: ${root.fitLabel(WallpaperService.fitMode)}`,
                                active: true,
                                accent: Theme.accentSky
                            },
                            {
                                idx: 5,
                                label: WallpaperService.parallaxEnabled ? "Parallax: ON" : "Parallax: OFF",
                                active: WallpaperService.parallaxEnabled,
                                accent: Theme.accentViolet
                            },
                            {
                                idx: 6,
                                label: WallpaperService.depthClockEnabled ? "Depth: ON" : "Depth: OFF",
                                active: WallpaperService.depthClockEnabled,
                                accent: Theme.accentCyan
                            },
                            {
                                idx: 7,
                                label: "Wallhaven ↗",
                                active: false,
                                accent: Theme.accentSky
                            }
                        ]
                        delegate: Rectangle {
                            required property var modelData
                            readonly property bool isFocused: root.activeFloor === 0 && root.settingIndex === modelData.idx
                            height: 30
                            radius: 15
                            implicitWidth: pillLbl.implicitWidth + 20
                            color: modelData.active
                                ? Qt.rgba(modelData.accent.r, modelData.accent.g, modelData.accent.b, 0.22)
                                : Qt.rgba(255, 255, 255, 0.06)
                            border.color: isFocused
                                ? "#ffffff"
                                : (modelData.active ? Qt.rgba(modelData.accent.r, modelData.accent.g, modelData.accent.b, 0.55) : Qt.rgba(1, 1, 1, 0.14))
                            border.width: isFocused ? 1.8 : 1

                            Text {
                                id: pillLbl
                                anchors.centerIn: parent
                                text: modelData.label
                                font.family: Theme.fontFamily
                                font.pixelSize: 11
                                font.bold: true
                                color: modelData.active ? Theme.textPrimary : Theme.textSecondary
                            }

                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    root.activeFloor = 0;
                                    root.settingIndex = modelData.idx;
                                    root.activateCurrentFloorItem();
                                }
                            }
                        }
                    }

                    // Close X
                    Rectangle {
                        width: 28
                        height: 28
                        radius: 14
                        color: closeBtnHover.containsMouse ? Qt.rgba(1, 0.35, 0.35, 0.3) : Qt.rgba(255, 255, 255, 0.06)
                        Text {
                            anchors.centerIn: parent
                            text: "✕"
                            font.pixelSize: 11
                            color: Theme.textSecondary
                        }
                        MouseArea {
                            id: closeBtnHover
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: ShellState.wallpaperThemeDialogOpen = false
                        }
                    }
                }
            }

            // ════════════════════════════════════════════════════════════════
            // FLOOR 1: Wallpapers Coverflow
            // ════════════════════════════════════════════════════════════════
            Item {
                id: floor1Container
                Layout.fillWidth: true
                Layout.preferredHeight: root.activeFloor === 1 ? 268 : 190
                opacity: root.activeFloor === 1 ? 1.0 : 0.44
                Behavior on Layout.preferredHeight { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
                Behavior on opacity { NumberAnimation { duration: 180 } }

                readonly property int sliceW: 58
                readonly property int centerW: root.activeFloor === 1 ? 450 : 340
                readonly property int gap: 9

                function xFor(idx) {
                    const cStart = (width - centerW) / 2;
                    if (idx === root.wallpaperIndex) return cStart;
                    if (idx < root.wallpaperIndex) return cStart - (root.wallpaperIndex - idx) * (sliceW + gap);
                    return cStart + centerW + gap + (idx - root.wallpaperIndex - 1) * (sliceW + gap);
                }

                // Floor label badge
                Rectangle {
                    anchors.top: parent.top
                    anchors.left: parent.left
                    z: 30
                    height: 24
                    radius: 12
                    implicitWidth: f1Txt.implicitWidth + 16
                    color: root.activeFloor === 1 ? Theme.accentAmber : Qt.rgba(0, 0, 0, 0.55)
                    border.color: root.activeFloor === 1 ? Theme.accentAmber : Theme.borderDim
                    border.width: 1
                    Text {
                        id: f1Txt
                        anchors.centerIn: parent
                        text: `WALLPAPERS (${(WallpaperService.wallpapers || []).length})`
                        font.family: Theme.fontMono
                        font.pixelSize: 10
                        font.bold: true
                        color: root.activeFloor === 1 ? "#071018" : Theme.textSecondary
                    }
                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.activeFloor = 1
                    }
                }

                Repeater {
                    model: WallpaperService.wallpapers || []
                    delegate: Item {
                        id: wpTile
                        required property string modelData
                        required property int index
                        readonly property string fullPath: modelData.indexOf("/") === 0 ? modelData : (WallpaperService.wallpaperDir + "/" + modelData)
                        readonly property bool isSelected: root.wallpaperIndex === index
                        readonly property bool isCurrent: WallpaperService.currentWallpaper === fullPath
                        readonly property int dist: Math.abs(index - root.wallpaperIndex)

                        width: isSelected ? floor1Container.centerW : floor1Container.sliceW
                        height: isSelected ? floor1Container.height : Math.max(120, floor1Container.height - 26 - dist * 10)
                        x: floor1Container.xFor(index)
                        anchors.verticalCenter: parent.verticalCenter
                        z: isSelected ? 20 : (15 - Math.min(14, dist))
                        opacity: isSelected ? 1.0 : Math.max(0.16, 0.9 - dist * 0.13)
                        visible: x + width > -90 && x < floor1Container.width + 90

                        Behavior on x { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
                        Behavior on width { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
                        Behavior on height { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }

                        Rectangle {
                            anchors.fill: parent
                            radius: isSelected ? 16 : 12
                            color: Theme.bgCard
                            border.color: isSelected && root.activeFloor === 1
                                ? "#ffffff"
                                : (isCurrent ? Theme.accentAmber : Qt.rgba(1, 1, 1, 0.16))
                            border.width: isSelected && root.activeFloor === 1 ? 2 : 1
                            clip: true

                            Image {
                                anchors.fill: parent
                                source: "file://" + wpTile.fullPath
                                fillMode: Image.PreserveAspectCrop
                                asynchronous: true
                                sourceSize.width: 640
                                sourceSize.height: 360
                            }

                            // Active checkmark badge
                            Rectangle {
                                visible: wpTile.isCurrent
                                anchors.top: parent.top
                                anchors.right: parent.right
                                anchors.margins: 10
                                width: 22
                                height: 22
                                radius: 11
                                color: Theme.accentAmber
                                Text {
                                    anchors.centerIn: parent
                                    text: "✓"
                                    font.pixelSize: 12
                                    font.bold: true
                                    color: "#071018"
                                }
                            }

                            // Bottom caption on selected card
                            Rectangle {
                                visible: isSelected
                                anchors.bottom: parent.bottom
                                anchors.left: parent.left
                                anchors.right: parent.right
                                height: 48
                                gradient: Gradient {
                                    GradientStop { position: 0.0; color: "transparent" }
                                    GradientStop { position: 1.0; color: Qt.rgba(0, 0, 0, 0.86) }
                                }
                                RowLayout {
                                    anchors.fill: parent
                                    anchors.leftMargin: 14
                                    anchors.rightMargin: 14
                                    Text {
                                        Layout.fillWidth: true
                                        text: wpTile.modelData.split("/").pop().replace(/\.[^.]+$/, "")
                                        font.family: Theme.fontFamily
                                        font.pixelSize: 12
                                        font.bold: true
                                        color: "#ffffff"
                                        elide: Text.ElideRight
                                    }
                                    Text {
                                        visible: root.activeFloor === 1 && !wpTile.isCurrent
                                        text: "↵ Apply"
                                        font.family: Theme.fontMono
                                        font.pixelSize: 10
                                        font.bold: true
                                        color: Theme.accentAmber
                                    }
                                }
                            }

                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    root.activeFloor = 1;
                                    if (root.wallpaperIndex === index) {
                                        WallpaperService.setWallpaper(wpTile.fullPath);
                                    } else {
                                        root.wallpaperIndex = index;
                                    }
                                }
                            }
                        }
                    }
                }
            }

            // ════════════════════════════════════════════════════════════════
            // FLOOR 2: Theme Palettes Coverflow
            // ════════════════════════════════════════════════════════════════
            Item {
                id: floor2Container
                Layout.fillWidth: true
                Layout.preferredHeight: root.activeFloor === 2 ? 142 : 96
                opacity: root.activeFloor === 2 ? 1.0 : 0.44
                Behavior on Layout.preferredHeight { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
                Behavior on opacity { NumberAnimation { duration: 180 } }

                readonly property int sliceW: 48
                readonly property int centerW: root.activeFloor === 2 ? 360 : 260
                readonly property int gap: 8

                function xFor(idx) {
                    const cStart = (width - centerW) / 2;
                    if (idx === root.themeIndex) return cStart;
                    if (idx < root.themeIndex) return cStart - (root.themeIndex - idx) * (sliceW + gap);
                    return cStart + centerW + gap + (idx - root.themeIndex - 1) * (sliceW + gap);
                }

                Rectangle {
                    anchors.top: parent.top
                    anchors.left: parent.left
                    z: 30
                    height: 24
                    radius: 12
                    implicitWidth: f2Txt.implicitWidth + 16
                    color: root.activeFloor === 2 ? Theme.accentSky : Qt.rgba(0, 0, 0, 0.55)
                    border.color: root.activeFloor === 2 ? Theme.accentSky : Theme.borderDim
                    border.width: 1
                    Text {
                        id: f2Txt
                        anchors.centerIn: parent
                        text: `THEMES (${(Theme.themeKeys || []).length})`
                        font.family: Theme.fontMono
                        font.pixelSize: 10
                        font.bold: true
                        color: root.activeFloor === 2 ? "#071018" : Theme.textSecondary
                    }
                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.activeFloor = 2
                    }
                }

                Repeater {
                    model: Theme.themeKeys || []
                    delegate: Item {
                        id: thTile
                        required property string modelData
                        required property int index
                        readonly property var pal: Theme.palettes[modelData] || Theme.palettes["deepspace"]
                        readonly property bool isSelected: root.themeIndex === index
                        readonly property bool isCurrent: Theme.currentThemeKey === modelData && !Theme.fromWallpaperActive
                        readonly property int dist: Math.abs(index - root.themeIndex)

                        width: isSelected ? floor2Container.centerW : floor2Container.sliceW
                        height: isSelected ? floor2Container.height : Math.max(66, floor2Container.height - 16 - dist * 5)
                        x: floor2Container.xFor(index)
                        anchors.verticalCenter: parent.verticalCenter
                        z: isSelected ? 20 : (15 - Math.min(14, dist))
                        opacity: isSelected ? 1.0 : Math.max(0.18, 0.9 - dist * 0.13)
                        visible: x + width > -80 && x < floor2Container.width + 80

                        Behavior on x { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
                        Behavior on width { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
                        Behavior on height { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }

                        Rectangle {
                            anchors.fill: parent
                            radius: isSelected ? 16 : 12
                            gradient: Gradient {
                                GradientStop { position: 0.0; color: thTile.pal.bgSurface }
                                GradientStop { position: 1.0; color: thTile.pal.bgBase }
                            }
                            border.color: isSelected && root.activeFloor === 2
                                ? "#ffffff"
                                : (isCurrent ? thTile.pal.accentSky : Qt.rgba(1, 1, 1, 0.16))
                            border.width: isSelected && root.activeFloor === 2 ? 2 : 1
                            clip: true

                            // Side slice color bar
                            Rectangle {
                                visible: !isSelected
                                anchors.centerIn: parent
                                width: 14
                                height: parent.height - 20
                                radius: 7
                                color: thTile.pal.accentSky
                            }

                            // Center card details + swatches
                            ColumnLayout {
                                visible: isSelected
                                anchors.fill: parent
                                anchors.margins: 14
                                spacing: 8

                                RowLayout {
                                    Layout.fillWidth: true
                                    Text {
                                        Layout.fillWidth: true
                                        text: thTile.pal.name || thTile.modelData
                                        font.family: Theme.fontFamily
                                        font.pixelSize: 15
                                        font.bold: true
                                        color: thTile.pal.textPrimary
                                        elide: Text.ElideRight
                                    }
                                    Rectangle {
                                        visible: thTile.isCurrent
                                        width: 20
                                        height: 20
                                        radius: 10
                                        color: thTile.pal.accentSky
                                        Text {
                                            anchors.centerIn: parent
                                            text: "✓"
                                            font.pixelSize: 11
                                            font.bold: true
                                            color: "#071018"
                                        }
                                    }
                                    Text {
                                        visible: root.activeFloor === 2 && !thTile.isCurrent
                                        text: "↵ Apply"
                                        font.family: Theme.fontMono
                                        font.pixelSize: 10
                                        font.bold: true
                                        color: thTile.pal.accentSky
                                    }
                                }

                                RowLayout {
                                    spacing: 8
                                    Repeater {
                                        model: [
                                            thTile.pal.accentSky,
                                            thTile.pal.accentCyan,
                                            thTile.pal.accentViolet,
                                            thTile.pal.accentEmerald,
                                            thTile.pal.accentAmber,
                                            thTile.pal.accentRose
                                        ]
                                        delegate: Rectangle {
                                            required property color modelData
                                            width: 22
                                            height: 22
                                            radius: 11
                                            color: modelData
                                            border.color: Qt.rgba(1, 1, 1, 0.28)
                                            border.width: 1
                                        }
                                    }
                                }
                            }

                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    root.activeFloor = 2;
                                    if (root.themeIndex === index) {
                                        Theme.setTheme(thTile.modelData);
                                    } else {
                                        root.themeIndex = index;
                                    }
                                }
                            }
                        }
                    }
                }
            }

            // ════════════════════════════════════════════════════════════════
            // FLOOR 3: Screen Shaders Coverflow
            // ════════════════════════════════════════════════════════════════
            Item {
                id: floor3Container
                Layout.fillWidth: true
                Layout.preferredHeight: root.activeFloor === 3 ? 114 : 82
                opacity: root.activeFloor === 3 ? 1.0 : 0.44
                Behavior on Layout.preferredHeight { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
                Behavior on opacity { NumberAnimation { duration: 180 } }

                readonly property int sliceW: 48
                readonly property int centerW: root.activeFloor === 3 ? 340 : 240
                readonly property int gap: 8

                function xFor(idx) {
                    const cStart = (width - centerW) / 2;
                    if (idx === root.shaderIndex) return cStart;
                    if (idx < root.shaderIndex) return cStart - (root.shaderIndex - idx) * (sliceW + gap);
                    return cStart + centerW + gap + (idx - root.shaderIndex - 1) * (sliceW + gap);
                }

                Rectangle {
                    anchors.top: parent.top
                    anchors.left: parent.left
                    z: 30
                    height: 24
                    radius: 12
                    implicitWidth: f3Txt.implicitWidth + 16
                    color: root.activeFloor === 3 ? Theme.accentViolet : Qt.rgba(0, 0, 0, 0.55)
                    border.color: root.activeFloor === 3 ? Theme.accentViolet : Theme.borderDim
                    border.width: 1
                    Text {
                        id: f3Txt
                        anchors.centerIn: parent
                        text: `SHADERS (${(HyprshadeService.shaders || []).length})`
                        font.family: Theme.fontMono
                        font.pixelSize: 10
                        font.bold: true
                        color: root.activeFloor === 3 ? "#071018" : Theme.textSecondary
                    }
                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.activeFloor = 3
                    }
                }

                Repeater {
                    model: root.shaderItems
                    delegate: Item {
                        id: shTile
                        required property string modelData
                        required property int index
                        readonly property bool isOffItem: modelData === "off"
                        readonly property var meta: isOffItem
                            ? ({ label: "Shader Off", desc: "Disable active screen shader", icon: "monitor" })
                            : HyprshadeService.shaderMeta(modelData)
                        readonly property bool isSelected: root.shaderIndex === index
                        readonly property bool isCurrent: isOffItem
                            ? !HyprshadeService.isActive
                            : (HyprshadeService.activeShader === modelData)
                        readonly property int dist: Math.abs(index - root.shaderIndex)

                        width: isSelected ? floor3Container.centerW : floor3Container.sliceW
                        height: isSelected ? floor3Container.height : Math.max(56, floor3Container.height - 14 - dist * 4)
                        x: floor3Container.xFor(index)
                        anchors.verticalCenter: parent.verticalCenter
                        z: isSelected ? 20 : (15 - Math.min(14, dist))
                        opacity: isSelected ? 1.0 : Math.max(0.18, 0.9 - dist * 0.13)
                        visible: x + width > -80 && x < floor3Container.width + 80

                        Behavior on x { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
                        Behavior on width { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
                        Behavior on height { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }

                        Rectangle {
                            anchors.fill: parent
                            radius: isSelected ? 15 : 11
                            color: ShellState.glassEnabled
                                ? Qt.rgba(Theme.bgBase.r, Theme.bgBase.g, Theme.bgBase.b, 0.72)
                                : Theme.bgCard
                            border.color: isSelected && root.activeFloor === 3
                                ? "#ffffff"
                                : (isCurrent ? Theme.accentViolet : Qt.rgba(1, 1, 1, 0.16))
                            border.width: isSelected && root.activeFloor === 3 ? 2 : 1
                            clip: true

                            // Side slice label
                            Text {
                                visible: !isSelected
                                anchors.centerIn: parent
                                text: shTile.isOffItem ? "OFF" : shTile.meta.label.substring(0, 3).toUpperCase()
                                font.family: Theme.fontMono
                                font.pixelSize: 10
                                font.bold: true
                                color: shTile.isCurrent ? Theme.accentViolet : Theme.textSecondary
                            }

                            // Center card content
                            RowLayout {
                                visible: isSelected
                                anchors.fill: parent
                                anchors.margins: 14
                                spacing: 12

                                Rectangle {
                                    width: 36
                                    height: 36
                                    radius: 10
                                    color: Qt.rgba(Theme.accentViolet.r, Theme.accentViolet.g, Theme.accentViolet.b, 0.18)
                                    border.color: Qt.rgba(Theme.accentViolet.r, Theme.accentViolet.g, Theme.accentViolet.b, 0.4)
                                    border.width: 1
                                    Icon {
                                        anchors.centerIn: parent
                                        name: shTile.meta.icon || "sparkles"
                                        size: 16
                                        color: Theme.accentViolet
                                    }
                                }

                                ColumnLayout {
                                    Layout.fillWidth: true
                                    spacing: 2
                                    Text {
                                        Layout.fillWidth: true
                                        text: shTile.meta.label
                                        font.family: Theme.fontFamily
                                        font.pixelSize: 13
                                        font.bold: true
                                        color: Theme.textPrimary
                                        elide: Text.ElideRight
                                    }
                                    Text {
                                        Layout.fillWidth: true
                                        text: shTile.meta.desc
                                        font.family: Theme.fontFamily
                                        font.pixelSize: 11
                                        color: Theme.textSecondary
                                        elide: Text.ElideRight
                                    }
                                }

                                Rectangle {
                                    visible: shTile.isCurrent
                                    width: 20
                                    height: 20
                                    radius: 10
                                    color: Theme.accentViolet
                                    Text {
                                        anchors.centerIn: parent
                                        text: "✓"
                                        font.pixelSize: 11
                                        font.bold: true
                                        color: "#071018"
                                    }
                                }
                            }

                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    root.activeFloor = 3;
                                    if (root.shaderIndex === index) {
                                        if (shTile.isOffItem) HyprshadeService.turnOff();
                                        else HyprshadeService.setShader(shTile.modelData);
                                    } else {
                                        root.shaderIndex = index;
                                    }
                                }
                            }
                        }
                    }
                }
            }

            // ════════════════════════════════════════════════════════════════
            // FLOORS 4–7: Compact Horizontal Floors (Styles, Fonts, FX, Auto)
            // ════════════════════════════════════════════════════════════════
            Repeater {
                model: [
                    { floor: 4, title: "STYLES",      keyName: "id" },
                    { floor: 5, title: "FONTS",       keyName: "id" },
                    { floor: 6, title: "FX",          keyName: "id" },
                    { floor: 7, title: "AUTO SWITCH", keyName: "sec" }
                ]

                delegate: Item {
                    id: extraFloor
                    required property var modelData
                    readonly property int floorNum: modelData.floor
                    readonly property bool isActiveFloor: root.activeFloor === floorNum
                    readonly property color floorAccent: floorNum === 4 ? Theme.accentCyan : (floorNum === 5 ? Theme.accentEmerald : (floorNum === 6 ? Theme.accentSky : Theme.accentAmber))
                    readonly property var floorItems: floorNum === 4 ? root.styleItems : (floorNum === 5 ? root.fontItems : (floorNum === 6 ? root.fxItems : root.autoItems))
                    readonly property int curIdx: floorNum === 4 ? root.styleIndex : (floorNum === 5 ? root.fontIndex : (floorNum === 6 ? root.fxIndex : root.autoIndex))
                    readonly property var activeVal: floorNum === 4
                        ? (!ShellState.plasticMode ? "flat" : (ShellState.glassStyle || "plastic"))
                        : (floorNum === 5 ? (ShellState.fontPreset || "cupertino") : (floorNum === 6 ? (WallpaperService.transitionType || "ink") : (WallpaperService.autoSwitchSeconds || 0)))
                    Layout.fillWidth: true
                    Layout.preferredHeight: isActiveFloor ? 78 : 54
                    opacity: isActiveFloor ? 1.0 : 0.48
                    Behavior on Layout.preferredHeight { NumberAnimation { duration: 200; easing.type: Easing.OutCubic } }
                    Behavior on opacity { NumberAnimation { duration: 160 } }

                    // Floor pill label on left
                    Rectangle {
                        anchors.verticalCenter: parent.verticalCenter
                        anchors.left: parent.left
                        z: 30
                        height: 24
                        radius: 12
                        implicitWidth: efLbl.implicitWidth + 16
                        color: extraFloor.isActiveFloor ? extraFloor.floorAccent : Qt.rgba(0, 0, 0, 0.55)
                        border.color: extraFloor.isActiveFloor ? extraFloor.floorAccent : Theme.borderDim
                        border.width: 1
                        Text {
                            id: efLbl
                            anchors.centerIn: parent
                            text: `${extraFloor.modelData.title} (${extraFloor.floorItems.length})`
                            font.family: Theme.fontMono
                            font.pixelSize: 10
                            font.bold: true
                            color: extraFloor.isActiveFloor ? "#071018" : Theme.textSecondary
                        }
                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.activeFloor = extraFloor.floorNum
                        }
                    }

                    // Centered cards row
                    Row {
                        anchors.centerIn: parent
                        spacing: 8

                        Repeater {
                            model: extraFloor.floorItems
                            delegate: Rectangle {
                                id: efCard
                                required property var modelData
                                required property int index
                                readonly property bool isSel: extraFloor.curIdx === index
                                readonly property bool isCurrent: modelData[extraFloor.modelData.keyName] === extraFloor.activeVal

                                width: isSel ? (extraFloor.isActiveFloor ? 250 : 180) : (extraFloor.isActiveFloor ? 66 : 52)
                                height: isSel ? extraFloor.height : Math.max(40, extraFloor.height - 14)
                                anchors.verticalCenter: parent.verticalCenter
                                radius: isSel ? 14 : 10
                                color: ShellState.glassEnabled
                                    ? Qt.rgba(Theme.bgBase.r, Theme.bgBase.g, Theme.bgBase.b, isSel ? 0.78 : 0.55)
                                    : (isSel ? Theme.bgCard : Theme.bgPill)
                                border.color: (isSel && extraFloor.isActiveFloor)
                                    ? "#ffffff"
                                    : (isCurrent ? extraFloor.floorAccent : Qt.rgba(1, 1, 1, 0.14))
                                border.width: (isSel && extraFloor.isActiveFloor) ? 2 : 1
                                clip: true

                                Behavior on width { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
                                Behavior on height { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }

                                // Side compact code
                                Text {
                                    visible: !isSel
                                    anchors.centerIn: parent
                                    text: modelData.shortLbl
                                    font.family: Theme.fontMono
                                    font.pixelSize: 10
                                    font.bold: true
                                    color: isCurrent ? extraFloor.floorAccent : Theme.textSecondary
                                }

                                // Selected center card content
                                RowLayout {
                                    visible: isSel
                                    anchors.fill: parent
                                    anchors.leftMargin: 12
                                    anchors.rightMargin: 12
                                    spacing: 10

                                    ColumnLayout {
                                        Layout.fillWidth: true
                                        spacing: 1
                                        Text {
                                            Layout.fillWidth: true
                                            text: modelData.label
                                            font.family: Theme.fontFamily
                                            font.pixelSize: extraFloor.isActiveFloor ? 13 : 11
                                            font.bold: true
                                            color: Theme.textPrimary
                                            elide: Text.ElideRight
                                        }
                                        Text {
                                            Layout.fillWidth: true
                                            visible: extraFloor.isActiveFloor
                                            text: modelData.desc
                                            font.family: Theme.fontFamily
                                            font.pixelSize: 10
                                            color: Theme.textSecondary
                                            elide: Text.ElideRight
                                        }
                                    }

                                    Rectangle {
                                        visible: isCurrent
                                        width: 18
                                        height: 18
                                        radius: 9
                                        color: extraFloor.floorAccent
                                        Text {
                                            anchors.centerIn: parent
                                            text: "✓"
                                            font.pixelSize: 10
                                            font.bold: true
                                            color: "#071018"
                                        }
                                    }
                                }

                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        const f = extraFloor.floorNum;
                                        root.activeFloor = f;
                                        if (f === 4) { root.styleIndex = index; root.applyStyleItem(modelData.id); }
                                        else if (f === 5) { root.fontIndex = index; ShellState.fontPreset = modelData.id; Theme.fontPreset = modelData.id; }
                                        else if (f === 6) { root.fxIndex = index; WallpaperService.setTransitionType(modelData.id); }
                                        else if (f === 7) { root.autoIndex = index; WallpaperService.setAutoSwitchSeconds(modelData.sec); }
                                    }
                                }
                            }
                        }
                    }
                }
            }

            // ── Bottom Keyboard Hint ────────────────────────────────────────
            Text {
                Layout.alignment: Qt.AlignHCenter
                text: "↑ ↓ Switch Floor  •  ← → Browse  •  ↵ / Space Apply  •  Esc / SUPER+W Close"
                font.family: Theme.fontMono
                font.pixelSize: 10
                color: Theme.textMuted
            }
        }
        } // end Flickable
    }
}
