import QtQuick
import Qt5Compat.GraphicalEffects
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import "../theme"
import "../services"

PanelWindow {
    id: root

    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }

    color: "transparent"
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.namespace: "quickshell:desktop:wallpaper"
    WlrLayershell.layer: WlrLayer.Background

    readonly property bool parallaxActive: WallpaperService.parallaxActive

    Item {
        id: stage
        anchors.fill: parent
        clip: true

        HoverHandler {
            id: desktopHover
            enabled: root.parallaxActive
            onHoveredChanged: {
                if (!hovered) {
                    WallpaperService.cursorNormX = 0.0;
                    WallpaperService.cursorNormY = 0.0;
                }
            }
            onPointChanged: {
                if (hovered && stage.width > 0 && stage.height > 0) {
                    WallpaperService.cursorNormX = ((point.position.x / stage.width) - 0.5) * 2.0;
                    WallpaperService.cursorNormY = ((point.position.y / stage.height) - 0.5) * 2.0;
                }
            }
        }

        MouseArea {
            anchors.fill: parent
            z: 20
            acceptedButtons: Qt.LeftButton | Qt.RightButton
            onClicked: mouse => {
                if (mouse.button === Qt.RightButton) {
                    ShellState.openDesktopMenu(mouse.x, mouse.y);
                } else if (ShellState.desktopContextMenuOpen) {
                    ShellState.closeDesktopMenu();
                }
            }
        }

    // Base background color with smooth transition
    Rectangle {
        anchors.fill: parent
        color: Theme.bgBase
        Behavior on color { ColorAnimation { duration: 800 } }
    }

    // Procedural Ambient Glow Orbs (Deepest Parallax Layer: 0.4x)
    Item {
        id: orbsLayer
        anchors.fill: parent
        visible: !ShellState.liteMode
        transform: Translate {
            x: -WallpaperService.animParallaxX * 14
            y: -WallpaperService.animParallaxY * 10
        }

        // Top-left ambient nebula orb
        Rectangle {
            width: root.width * 0.75
            height: root.height * 0.75
            radius: width / 2
            x: -width * 0.2
            y: -height * 0.2
            color: Theme.accentViolet
            opacity: 0.14

            Behavior on color { ColorAnimation { duration: 1200 } }
        }

        // Bottom-right ambient glow orb
        Rectangle {
            width: root.width * 0.75
            height: root.height * 0.75
            radius: width / 2
            x: root.width - width * 0.8
            y: root.height - height * 0.8
            color: Theme.accentSky
            opacity: 0.12

            Behavior on color { ColorAnimation { duration: 1200 } }
        }
    }

    // Ambient Mirror-Fill Backdrop (auto-active only in Fit mode when aspect ratio differs from screen, e.g. 1:1 album covers)
    Item {
        id: ambientFillLayer
        anchors.fill: parent
        z: 0
        readonly property real imgAspect: (ambientSrc.status === Image.Ready && ambientSrc.implicitHeight > 0)
            ? (ambientSrc.implicitWidth / ambientSrc.implicitHeight)
            : (16.0 / 9.0)
        readonly property real scrAspect: height > 0 ? (width / height) : (16.0 / 9.0)
        readonly property bool isActive: WallpaperService.fitMode === "fit"
            && !WallpaperService.showingGradient
            && WallpaperService.currentWallpaper.length > 0
            && Math.abs(imgAspect - scrAspect) > 0.20

        visible: isActive && !ShellState.liteMode
        scale: root.parallaxActive ? 1.08 : 1.0
        Behavior on scale { NumberAnimation { duration: 450; easing.type: Easing.OutCubic } }

        transform: Translate {
            x: -WallpaperService.animParallaxX * 24
            y: -WallpaperService.animParallaxY * 14
        }

        Image {
            id: ambientSrc
            anchors.fill: parent
            source: WallpaperService.currentWallpaper ? ("file://" + WallpaperService.currentWallpaper) : ""
            fillMode: Image.PreserveAspectCrop
            sourceSize: Qt.size(256, 144)
            autoTransform: true
            smooth: true
            asynchronous: true
            cache: !WallpaperService.showingMediaArt
            visible: false
        }

        HueSaturation {
            id: ambientSat
            anchors.fill: parent
            source: ambientSrc
            saturation: 0.24
            visible: false
        }

        FastBlur {
            anchors.fill: parent
            source: ambientSat
            radius: 48
            transparentBorder: false
        }

        // Subtle dark scrim so the sharp centered cover pops cleanly without muddy banding
        Rectangle {
            anchors.fill: parent
            color: Qt.rgba(0, 0, 0, 0.26)
        }
    }

    // Image Cross-Fading Layers (Mid-Ground Parallax Layer: 1.0x + 3D Tilt)
    Item {
        id: crossFadeLayer
        anchors.fill: parent
        z: 1
        visible: !WallpaperService.showingGradient && WallpaperService.currentWallpaper.length > 0
        scale: root.parallaxActive ? 1.08 : 1.0

        // Soft horizontal edge feathering when ambient fill is active (melts square cover edges into the blur)
        layer.enabled: ambientFillLayer.isActive && !ShellState.liteMode
        layer.effect: OpacityMask {
            maskSource: Rectangle {
                width: crossFadeLayer.width
                height: crossFadeLayer.height
                color: "transparent"

                readonly property real fittedW: Math.min(crossFadeLayer.width, crossFadeLayer.height * ambientFillLayer.imgAspect)
                readonly property real leftFrac: Math.max(0.0, (width - fittedW) * 0.5 / Math.max(1, width))
                readonly property real featherFrac: Math.min(0.14, (fittedW * 0.14) / Math.max(1, width))

                Rectangle {
                    anchors.fill: parent
                    gradient: Gradient {
                        orientation: Gradient.Horizontal
                        GradientStop { position: 0.0; color: "transparent" }
                        GradientStop { position: Math.max(0.001, parent.parent.leftFrac); color: "transparent" }
                        GradientStop { position: Math.min(0.49, parent.parent.leftFrac + parent.parent.featherFrac); color: "#FFFFFF" }
                        GradientStop { position: Math.max(0.51, 1.0 - parent.parent.leftFrac - parent.parent.featherFrac); color: "#FFFFFF" }
                        GradientStop { position: Math.min(0.999, 1.0 - parent.parent.leftFrac); color: "transparent" }
                        GradientStop { position: 1.0; color: "transparent" }
                    }
                }
            }
        }

        Behavior on scale {
            NumberAnimation { duration: 450; easing.type: Easing.OutCubic }
        }

        transform: [
            Translate {
                x: -WallpaperService.animParallaxX * 34
                y: -WallpaperService.animParallaxY * 20
            },
            Rotation {
                origin.x: crossFadeLayer.width / 2
                origin.y: crossFadeLayer.height / 2
                axis { x: 0; y: 1; z: 0 }
                angle: root.parallaxActive ? (WallpaperService.cursorNormX * 1.1 + WallpaperService.wsNormX * 0.4) * WallpaperService.parallaxStrength : 0
                Behavior on angle { SpringAnimation { spring: 2.6; damping: 0.45; epsilon: 0.01 } }
            },
            Rotation {
                origin.x: crossFadeLayer.width / 2
                origin.y: crossFadeLayer.height / 2
                axis { x: 1; y: 0; z: 0 }
                angle: root.parallaxActive ? -(WallpaperService.cursorNormY * 0.9) * WallpaperService.parallaxStrength : 0
                Behavior on angle { SpringAnimation { spring: 2.6; damping: 0.45; epsilon: 0.01 } }
            }
        ]

        property bool activeIsA: true
        property bool isTransitioning: false
        property bool hasInitialLoad: false
        property real transitionProgress: 0.0
        property string pendingUrl: ""

        Image {
            id: imgA
            anchors.fill: parent
            z: crossFadeLayer.activeIsA ? 2 : 1
            fillMode: WallpaperService.qmlFillMode
            autoTransform: true
            smooth: true
            asynchronous: true
            cache: true
            opacity: 1.0
            onStatusChanged: {
                if (status === Image.Ready && !crossFadeLayer.activeIsA && crossFadeLayer.pendingUrl === String(source)) {
                    crossFadeLayer.beginTransition();
                }
            }
        }

        Image {
            id: imgB
            anchors.fill: parent
            z: crossFadeLayer.activeIsA ? 1 : 2
            fillMode: WallpaperService.qmlFillMode
            autoTransform: true
            smooth: true
            asynchronous: true
            cache: true
            opacity: 1.0
            onStatusChanged: {
                if (status === Image.Ready && crossFadeLayer.activeIsA && crossFadeLayer.pendingUrl === String(source)) {
                    crossFadeLayer.beginTransition();
                }
            }
        }

        ShaderEffectSource {
            id: srcA
            sourceItem: imgA
            live: crossFadeLayer.isTransitioning
            hideSource: false
            smooth: true
        }

        ShaderEffectSource {
            id: srcB
            sourceItem: imgB
            live: crossFadeLayer.isTransitioning
            hideSource: false
            smooth: true
        }

        ShaderEffect {
            id: transitionEffect
            anchors.fill: parent
            z: 5
            visible: crossFadeLayer.isTransitioning

            property variant uFrom: crossFadeLayer.activeIsA ? srcA : srcB
            property variant uTo: crossFadeLayer.activeIsA ? srcB : srcA
            property real uProgress: crossFadeLayer.transitionProgress
            property real uMode: {
                const t = WallpaperService.transitionType;
                if (t === "wipe") return 1.0;
                if (t === "zoom") return 2.0;
                if (t === "burn") return 3.0;
                if (t === "fade") return 4.0;
                if (t === "ink") return 5.0;
                return 0.0; // ripple
            }
            property vector2d uResolution: Qt.vector2d(Math.max(1, crossFadeLayer.width), Math.max(1, crossFadeLayer.height))
            property color uAccentColor: Theme.accentCyan

            fragmentShader: Qt.resolvedUrl("wallpaper_transition.frag.qsb")
        }

        NumberAnimation {
            id: transAnim
            target: crossFadeLayer
            property: "transitionProgress"
            from: 0.0
            to: 1.0
            duration: 900
            easing.type: Easing.InOutCubic
            onFinished: crossFadeLayer.finishTransition()
        }

        function beginTransition() {
            pendingUrl = "";
            if (ShellState.liteMode) {
                activeIsA = !activeIsA;
                return;
            }
            srcA.scheduleUpdate();
            srcB.scheduleUpdate();
            transitionProgress = 0.0;
            isTransitioning = true;
            transAnim.restart();
        }

        function finishTransition() {
            activeIsA = !activeIsA;
            isTransitioning = false;
            transitionProgress = 0.0;
        }

        function loadWallpaper(url) {
            if (!url || url.length === 0) return;
            const fullUrl = url.startsWith("file://") ? url : ("file://" + url);
            if (!hasInitialLoad) {
                hasInitialLoad = true;
                activeIsA = true;
                imgA.source = fullUrl;
                return;
            }
            const curImg = activeIsA ? imgA : imgB;
            if (String(curImg.source) === fullUrl) return;

            if (isTransitioning) {
                transAnim.stop();
                finishTransition();
            }

            const nextImg = activeIsA ? imgB : imgA;
            pendingUrl = fullUrl;
            nextImg.source = fullUrl;
            if (nextImg.status === Image.Ready) {
                beginTransition();
            }
        }
    }

    // Subtle dark scrim overlay for UI contrast
    Rectangle {
        anchors.fill: parent
        color: "#000000"
        opacity: WallpaperService.dimOpacity

        Behavior on opacity {
            NumberAnimation { duration: 400 }
        }
    }

    // ── Depth Clock Layer 2: Giant Editorial Clock BEHIND Subject Cutout ────
    Item {
        id: depthClockLayer
        anchors.fill: parent
        z: 3
        visible: WallpaperService.depthClockEnabled && !ShellState.liteMode

        property string timeStr: ""
        property string dateStr: ""

        function updateClock() {
            const now = new Date();
            const h24 = now.getHours();
            const mins = String(now.getMinutes()).padStart(2, "0");
            if (ShellState.use24Hour) {
                depthClockLayer.timeStr = String(h24).padStart(2, "0") + ":" + mins;
            } else {
                const h12 = h24 % 12 === 0 ? 12 : h24 % 12;
                depthClockLayer.timeStr = String(h12) + ":" + mins;
            }
            depthClockLayer.dateStr = Qt.formatDate(now, "dddd • MMMM d").toUpperCase();
        }

        Component.onCompleted: updateClock()

        Connections {
            target: ShellState
            function onUse24HourChanged() {
                depthClockLayer.updateClock();
            }
        }

        Timer {
            interval: 15000
            running: depthClockLayer.visible
            repeat: true
            triggeredOnStart: true
            onTriggered: depthClockLayer.updateClock()
        }

        Column {
            anchors.horizontalCenter: parent.horizontalCenter
            y: parent.height * 0.24
            spacing: 2

            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                text: depthClockLayer.dateStr
                font.family: Theme.fontMono
                font.pixelSize: 15
                font.bold: true
                font.letterSpacing: 4
                color: Qt.rgba(1, 1, 1, 0.86)
            }

            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                text: depthClockLayer.timeStr
                font.family: Theme.fontFamily
                font.pixelSize: Math.round(Math.min(280, depthClockLayer.height * 0.28))
                font.bold: true
                color: Qt.rgba(1, 1, 1, 0.94)
            }
        }
    }

    // ── Depth Clock Layer 3: Cached Foreground Subject Cutout (synced parallax)
    Item {
        id: depthMaskLayer
        anchors.fill: parent
        z: 4
        visible: WallpaperService.depthClockEnabled && !ShellState.liteMode && !WallpaperService.showingGradient && WallpaperService.depthMaskPath.length > 0
        scale: root.parallaxActive ? 1.08 : 1.0

        Behavior on scale {
            NumberAnimation { duration: 450; easing.type: Easing.OutCubic }
        }

        transform: Translate {
            x: -WallpaperService.animParallaxX * 34
            y: -WallpaperService.animParallaxY * 20
        }

        Image {
            anchors.fill: parent
            source: WallpaperService.depthMaskPath ? ("file://" + WallpaperService.depthMaskPath) : ""
            fillMode: WallpaperService.qmlFillMode
            autoTransform: true
            asynchronous: true
            cache: true
            smooth: true
            opacity: status === Image.Ready ? 1.0 : 0.0
            Behavior on opacity { NumberAnimation { duration: 280; easing.type: Easing.OutCubic } }
        }
    }

    // Live Ambient Atmosphere Shader (Aurora / Rain / Motes — zero cost when OFF or in Lite Mode)
    ShaderEffect {
        id: atmosphereLayer
        anchors.fill: parent
        z: 6
        readonly property bool isActive: !ShellState.liteMode && WallpaperService.atmosphereMode !== "off"
        visible: isActive

        property real uTime: 0.0
        property real uMode: {
            const m = WallpaperService.atmosphereMode;
            if (m === "rain") return 1.0;
            if (m === "motes") return 2.0;
            return 0.0;
        }
        property vector2d uResolution: Qt.vector2d(Math.max(1, width), Math.max(1, height))
        property color uAccentA: Theme.accentCyan
        property color uAccentB: Theme.accentViolet

        NumberAnimation on uTime {
            from: 0
            to: 1000
            duration: 1000000
            loops: Animation.Infinite
            running: atmosphereLayer.isActive
        }

        fragmentShader: Qt.resolvedUrl("ambient_atmosphere.frag.qsb")
    }

    // React to wallpaper source changes
    Connections {
        target: WallpaperService
        function onCurrentWallpaperChanged() {
            crossFadeLayer.loadWallpaper(WallpaperService.currentWallpaper);
        }
    }

    Component.onCompleted: {
        crossFadeLayer.loadWallpaper(WallpaperService.currentWallpaper);
    }
    } // end stage
}
