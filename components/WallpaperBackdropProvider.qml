import QtQuick
import Qt5Compat.GraphicalEffects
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

        // Blurred ambient fill behind Fit-mode square/portrait covers so side Glass widgets refract album colors
        Item {
            anchors.fill: parent
            readonly property real imgAspect: (wpBackdropImage.status === Image.Ready && wpBackdropImage.implicitHeight > 0)
                ? (wpBackdropImage.implicitWidth / wpBackdropImage.implicitHeight)
                : (16.0 / 9.0)
            readonly property real scrAspect: height > 0 ? (width / height) : (16.0 / 9.0)
            visible: WallpaperService.fitMode === "fit"
                && !WallpaperService.showingGradient
                && WallpaperService.currentWallpaper.length > 0
                && Math.abs(imgAspect - scrAspect) > 0.20

            Image {
                id: wpAmbSrc
                anchors.fill: parent
                source: WallpaperService.currentWallpaper ? ("file://" + WallpaperService.currentWallpaper) : ""
                fillMode: Image.PreserveAspectCrop
                sourceSize: Qt.size(192, 108)
                autoTransform: true
                smooth: true
                asynchronous: false
                cache: !WallpaperService.showingMediaArt
                visible: false
            }

            FastBlur {
                anchors.fill: parent
                source: wpAmbSrc
                radius: 40
                transparentBorder: false
            }

            Rectangle {
                anchors.fill: parent
                color: Qt.rgba(0, 0, 0, 0.24)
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

            readonly property real imgAspect: (status === Image.Ready && implicitHeight > 0)
                ? (implicitWidth / implicitHeight)
                : (16.0 / 9.0)
            readonly property real scrAspect: height > 0 ? (width / height) : (16.0 / 9.0)
            readonly property bool needsFeather: WallpaperService.fitMode === "fit"
                && !WallpaperService.showingGradient
                && WallpaperService.currentWallpaper.length > 0
                && Math.abs(imgAspect - scrAspect) > 0.20

            layer.enabled: needsFeather
            layer.effect: OpacityMask {
                maskSource: Rectangle {
                    width: wpBackdropImage.width
                    height: wpBackdropImage.height
                    color: "transparent"

                    readonly property real fittedW: Math.min(wpBackdropImage.width, wpBackdropImage.height * wpBackdropImage.imgAspect)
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
