import QtQuick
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

    // Image Cross-Fading Layers (Mid-Ground Parallax Layer: 1.0x + 3D Tilt)
    Item {
        id: crossFadeLayer
        anchors.fill: parent
        visible: WallpaperService.mode !== "gradient" && WallpaperService.currentWallpaper.length > 0
        scale: root.parallaxActive ? 1.08 : 1.0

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

    // Celestial Skybox: Procedural Starfield & Constellations (Foreground Parallax Layer: 1.5x)
    Item {
        id: skyboxLayer
        anchors.fill: parent
        visible: opacity > 0
        opacity: (ShellState.skyboxEnabled && !ShellState.liteMode) ? 1.0 : 0.0
        scale: root.parallaxActive ? 1.09 : 1.0

        Behavior on scale {
            NumberAnimation { duration: 450; easing.type: Easing.OutCubic }
        }

        transform: Translate {
            x: -WallpaperService.animParallaxX * 52
            y: -WallpaperService.animParallaxY * 32
        }

        Behavior on opacity {
            NumberAnimation { duration: 800; easing.type: Easing.InOutQuad }
        }

        Canvas {
            id: skyCanvas
            anchors.fill: parent
            renderTarget: Canvas.FramebufferObject

            property var stars: []
            property var constellations: []
            property string lastDaySeed: ""

            function initSkybox() {
                if (width <= 0 || height <= 0) return;

                const today = new Date();
                const daySeedStr = today.getFullYear() + "-" + (today.getMonth() + 1) + "-" + today.getDate();
                lastDaySeed = daySeedStr;

                // Seed hash from date (1 unique celestial map per calendar day)
                let seed = 1337;
                for (let c = 0; c < daySeedStr.length; c++) {
                    seed = (seed * 31 + daySeedStr.charCodeAt(c)) % 233280;
                }

                function rnd() {
                    seed = (seed * 9301 + 49297) % 233280;
                    return seed / 233280;
                }

                const starList = [];
                const count = 120;
                for (let i = 0; i < count; i++) {
                    const sx = rnd() * width;
                    const sy = rnd() * (height * 0.75); // Upper 75% night sky
                    const sr = 0.8 + rnd() * 1.6;
                    const tint = (i % 3 === 0) ? "#E0F2FE" : ((i % 4 === 0) ? "#FEF3C7" : "#FFFFFF");
                    starList.push({
                        x: sx,
                        y: sy,
                        r: sr,
                        tint: tint,
                        alpha: 0.35 + rnd() * 0.55
                    });
                }
                stars = starList;

                // Deterministic daily constellation lines
                const cx1 = width * (0.18 + rnd() * 0.1);
                const cy1 = height * (0.14 + rnd() * 0.1);
                const c1 = [
                    { x: cx1, y: cy1 },
                    { x: cx1 + 45, y: cy1 - 25 },
                    { x: cx1 + 95, y: cy1 - 15 },
                    { x: cx1 + 140, y: cy1 - 45 },
                    { x: cx1 + 125, y: cy1 + 15 },
                    { x: cx1 + 55, y: cy1 + 25 },
                    { x: cx1, y: cy1 }
                ];

                const cx2 = width * (0.68 + rnd() * 0.1);
                const cy2 = height * (0.12 + rnd() * 0.1);
                const c2 = [
                    { x: cx2, y: cy2 },
                    { x: cx2 + 35, y: cy2 + 30 },
                    { x: cx2 + 75, y: cy2 + 10 },
                    { x: cx2 + 115, y: cy2 + 40 },
                    { x: cx2 + 155, y: cy2 + 20 }
                ];

                constellations = [c1, c2];
                requestPaint();
            }

            // Midnight date-check timer (checks every 10 minutes, repaints ONLY if day changed)
            Timer {
                interval: 600000
                running: true
                repeat: true
                onTriggered: {
                    const now = new Date();
                    const curSeed = now.getFullYear() + "-" + (now.getMonth() + 1) + "-" + now.getDate();
                    if (curSeed !== skyCanvas.lastDaySeed) {
                        skyCanvas.initSkybox();
                    }
                }
            }

            onWidthChanged: initSkybox()
            onHeightChanged: initSkybox()
            Component.onCompleted: initSkybox()

            onPaint: {
                const ctx = getContext("2d");
                ctx.clearRect(0, 0, width, height);

                // 1. Draw Constellation Lines
                ctx.strokeStyle = "rgba(186, 230, 253, 0.15)";
                ctx.lineWidth = 1;
                for (let c = 0; c < constellations.length; c++) {
                    const pts = constellations[c];
                    if (pts.length > 1) {
                        ctx.beginPath();
                        ctx.moveTo(pts[0].x, pts[0].y);
                        for (let p = 1; p < pts.length; p++) {
                            ctx.lineTo(pts[p].x, pts[p].y);
                        }
                        ctx.stroke();

                        // Constellation star joints
                        for (let p = 0; p < pts.length; p++) {
                            ctx.fillStyle = "rgba(224, 242, 254, 0.8)";
                            ctx.beginPath();
                            ctx.arc(pts[p].x, pts[p].y, 2.2, 0, 2 * Math.PI);
                            ctx.fill();
                        }
                    }
                }

                // 2. Draw Static Stars (zero CPU redraws)
                for (let i = 0; i < stars.length; i++) {
                    const s = stars[i];
                    ctx.fillStyle = s.tint;
                    ctx.globalAlpha = Math.min(1.0, Math.max(0.1, s.alpha));
                    ctx.beginPath();
                    ctx.arc(s.x, s.y, s.r, 0, 2 * Math.PI);
                    ctx.fill();
                }
                ctx.globalAlpha = 1.0;

                // 3. Crescent Moon Glow in Top-Right
                const mx = width * 0.88;
                const my = height * 0.14;
                const moonGlow = ctx.createRadialGradient(mx, my, 4, mx, my, 45);
                moonGlow.addColorStop(0, "rgba(254, 243, 199, 0.22)");
                moonGlow.addColorStop(0.5, "rgba(224, 242, 254, 0.08)");
                moonGlow.addColorStop(1, "rgba(0, 0, 0, 0)");
                ctx.fillStyle = moonGlow;
                ctx.beginPath();
                ctx.arc(mx, my, 45, 0, 2 * Math.PI);
                ctx.fill();

                // Moon Disc with subtle shadow to create a crescent
                ctx.fillStyle = "rgba(254, 243, 199, 0.88)";
                ctx.beginPath();
                ctx.arc(mx, my, 12, 0, 2 * Math.PI);
                ctx.fill();

                ctx.fillStyle = "rgba(15, 23, 42, 0.92)";
                ctx.beginPath();
                ctx.arc(mx + 5, my - 3, 11, 0, 2 * Math.PI);
                ctx.fill();
            }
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
