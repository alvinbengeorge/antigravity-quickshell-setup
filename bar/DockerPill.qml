import QtQuick
import QtQuick.Layouts
import Quickshell
import "../theme"
import "../services"
import "../components"

Rectangle {
    id: root
    readonly property bool lightBackdrop: glassBg.autoLightBackdrop
    readonly property color glassTextPrimary: glassBg.adaptiveTextPrimary
    readonly property color glassTextMuted: glassBg.adaptiveTextMuted
    height: 34
    radius: height / 2
    color: ShellState.appleGlassEnabled ? "transparent" : (ShellState.glassEnabled ? Qt.rgba(Theme.bgBase.r, Theme.bgBase.g, Theme.bgBase.b, 0.48) : (mouseArea.containsMouse ? Theme.bgHover : Theme.bgPill))
    border.color: ShellState.glassEnabled ? "transparent" : (mouseArea.containsMouse ? Theme.accentSky : Theme.borderDim)
    border.width: ShellState.glassEnabled ? 0 : 1

    LiquidGlassSurface {
        id: glassBg
        radius: root.radius
        visible: ShellState.glassEnabled
        textProtection: true
        accentColor: DockerService.daemonRunning && DockerService.summary.running > 0 ? Theme.accentEmerald : Theme.accentSky
        hovered: mouseArea.containsMouse
        pressed: mouseArea.pressed
    }

    Behavior on color { ColorAnimation { duration: 150 } }
    Behavior on border.color { ColorAnimation { duration: 150 } }

    implicitWidth: contentRow.implicitWidth + 20

    RowLayout {
        id: contentRow
        anchors.centerIn: parent
        spacing: 7

        // Docker Layers Icon
        Icon {
            name: "layers"
            size: 14
            color: mouseArea.containsMouse ? Theme.accentSky : root.glassTextPrimary
        }

        // Running Count
        Text {
            text: !DockerService.daemonRunning ? "OFFLINE" : DockerService.summary.running
            font.family: Theme.fontMono
            font.pixelSize: 11
            font.bold: true
            color: {
                if (!DockerService.daemonRunning) return Theme.accentRose;
                if (DockerService.summary.running > 0) return Theme.accentEmerald;
                return root.glassTextMuted;
            }
        }

        // Total count visible on hover
        Text {
            visible: mouseArea.containsMouse && DockerService.daemonRunning
            text: "/" + DockerService.summary.total
            font.family: Theme.fontMono
            font.pixelSize: 10
            color: root.glassTextMuted
        }
    }

    MouseArea {
        id: mouseArea
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        acceptedButtons: Qt.LeftButton | Qt.RightButton

        onClicked: mouse => {
            if (mouse.button === Qt.LeftButton) {
                ShellState.toggleDocker();
            } else if (mouse.button === Qt.RightButton) {
                DockerService.refresh();
                DockerService.updateStats();
            }
        }
    }
}
