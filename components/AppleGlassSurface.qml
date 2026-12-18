import QtQuick
import "../theme"
import "../services"

Item {
    id: root

    property real radius: 20
    property bool hovered: false
    property bool pressed: false
    property color accentColor: Theme.accentCyan
    property bool showShadow: true

    property real widgetX: 0
    property real widgetY: 0
    property real screenWidth: 1920
    property real screenHeight: 1080

    anchors.fill: parent
    z: -1

    // ── Soft ambient depth shadow ───────────────────────────────────────
    Rectangle {
        anchors.fill: parent
        anchors.topMargin: 2
        anchors.bottomMargin: -2
        radius: root.radius
        visible: root.showShadow
        color: Qt.rgba(0, 0, 0, root.hovered ? 0.34 : 0.22)
        z: -2
        Behavior on color { ColorAnimation { duration: 150 } }
    }

    // ── Offscreen screen-sized wallpaper source for Snell refraction ────
    Item {
        id: wpBackdropStage
        width: Math.max(1, root.screenWidth)
        height: Math.max(1, root.screenHeight)
        clip: true
        visible: false

        Image {
            id: wpBackdropImage
            anchors.fill: parent
            source: WallpaperService.currentWallpaper ? ("file://" + WallpaperService.currentWallpaper) : ""
            fillMode: WallpaperService.qmlFillMode
            autoTransform: true
            scale: WallpaperService.parallaxActive ? 1.08 : 1.0
            asynchronous: true
            cache: true
            smooth: true

            Behavior on scale {
                NumberAnimation { duration: 450; easing.type: Easing.OutCubic }
            }

            transform: Translate {
                x: -WallpaperService.animParallaxX * 34
                y: -WallpaperService.animParallaxY * 20
            }
        }
    }

    ShaderEffectSource {
        id: wpBackdropSource
        sourceItem: wpBackdropStage
        live: true
        hideSource: true
        smooth: true
        textureSize: Qt.size(Math.max(1, Math.round(root.screenWidth)), Math.max(1, Math.round(root.screenHeight)))
    }

    // ── Actual Apple Liquid Glass Shader (Snell + Dispersion + Caustics) ─
    ShaderEffect {
        id: appleGlassEffect
        anchors.fill: parent
        z: -1

        property variant uBackdrop: wpBackdropSource
        property color uAccentColor: root.accentColor
        property vector4d uRect: Qt.vector4d(root.widgetX, root.widgetY, Math.max(1, root.width), Math.max(1, root.height))
        property vector2d uScreenSize: Qt.vector2d(Math.max(1, root.screenWidth), Math.max(1, root.screenHeight))
        property vector2d uSize: Qt.vector2d(Math.max(1, root.width), Math.max(1, root.height))
        property real uRadius: root.radius
        property real uHover: root.hovered ? 1.0 : 0.0
        property real uPressed: root.pressed ? 1.0 : 0.0

        Behavior on uHover { NumberAnimation { duration: 160 } }
        Behavior on uPressed { NumberAnimation { duration: 100 } }
        Behavior on uAccentColor { ColorAnimation { duration: 750; easing.type: Easing.OutCubic } }

        fragmentShader: Qt.resolvedUrl("apple_glass.frag.qsb")
    }
}
