import QtQuick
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
}
