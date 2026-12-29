import QtQuick
import "../theme"
import "../services"

Item {
    id: root

    property var targetWindow: null
    readonly property real screenWidth: (targetWindow && targetWindow.screen) ? targetWindow.screen.width : 1920
    readonly property real screenHeight: (targetWindow && targetWindow.screen) ? targetWindow.screen.height : 1080
    readonly property alias backdropSource: wpBackdropSource

    width: 1
    height: 1
    visible: false

    Item {
        id: wpBackdropStage
        width: Math.max(1, root.screenWidth)
        height: Math.max(1, root.screenHeight)
        clip: true
        visible: false

        // Base background color (only in Gradient mode so dark theme base never bleeds behind bright images)
        Rectangle {
            anchors.fill: parent
            visible: WallpaperService.showingGradient
            color: Theme.bgBase
            Behavior on color { ColorAnimation { duration: 800 } }
        }

        // Procedural Ambient Glow Orbs (shown in Gradient mode, synced parallax)
        Item {
            anchors.fill: parent
            visible: WallpaperService.showingGradient && !ShellState.liteMode
            transform: Translate {
                x: -WallpaperService.animParallaxX * 14
                y: -WallpaperService.animParallaxY * 10
            }

            Rectangle {
                width: wpBackdropStage.width * 0.75
                height: wpBackdropStage.height * 0.75
                radius: width / 2
                x: -width * 0.2
                y: -height * 0.2
                color: Theme.accentViolet
                opacity: 0.14
                Behavior on color { ColorAnimation { duration: 1200 } }
            }

            Rectangle {
                width: wpBackdropStage.width * 0.75
                height: wpBackdropStage.height * 0.75
                radius: width / 2
                x: wpBackdropStage.width - width * 0.8
                y: wpBackdropStage.height - height * 0.8
                color: Theme.accentSky
                opacity: 0.12
                Behavior on color { ColorAnimation { duration: 1200 } }
            }
        }

        Image {
            id: wpBackdropImage
            anchors.fill: parent
            visible: !WallpaperService.showingGradient && WallpaperService.currentWallpaper.length > 0
            source: WallpaperService.currentWallpaper ? ("file://" + WallpaperService.currentWallpaper) : ""
            fillMode: WallpaperService.qmlFillMode
            autoTransform: true
            scale: WallpaperService.parallaxActive ? 1.08 : 1.0
            asynchronous: false
            cache: !WallpaperService.showingMediaArt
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
}
