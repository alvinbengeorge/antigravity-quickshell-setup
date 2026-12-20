import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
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
    implicitWidth: dnfRow.implicitWidth + 18

    color: ShellState.appleGlassEnabled ? "transparent" : (ShellState.glassEnabled ? Qt.rgba(Theme.bgBase.r, Theme.bgBase.g, Theme.bgBase.b, 0.48) : (dnfMouse.containsMouse ? Theme.bgHover : Theme.bgPill))
    border.color: ShellState.glassEnabled ? "transparent" : (SystemStats.dnfUpdates > 0 ? Theme.accentAmber : Theme.borderDim)
    border.width: ShellState.glassEnabled ? 0 : 1

    LiquidGlassSurface {
        id: glassBg
        radius: root.radius
        visible: ShellState.glassEnabled
        textProtection: true
        accentColor: SystemStats.dnfUpdates > 0 ? Theme.accentAmber : Theme.accentSky
        hovered: dnfMouse.containsMouse
        pressed: dnfMouse.pressed
    }

    RowLayout {
        id: dnfRow
        anchors.centerIn: parent
        spacing: 5

        Icon {
            name: "hard-drive"
            size: 12
            color: SystemStats.dnfUpdates > 0
                ? glassBg.adaptiveAccent(Theme.accentAmber)
                : (SystemStats.dnfUpdates === 0 ? glassBg.adaptiveAccent(Theme.accentEmerald) : root.glassTextMuted)
        }

        Text {
            text: SystemStats.dnfChecking
                ? "DNF ..."
                : (SystemStats.dnfUpdates > 0 ? `${SystemStats.dnfUpdates} upd` : (SystemStats.dnfUpdates === 0 ? "DNF OK" : "DNF"))
            font.family: Theme.fontMono
            font.pixelSize: 11
            font.bold: SystemStats.dnfUpdates > 0
            color: SystemStats.dnfUpdates > 0
                ? glassBg.adaptiveAccent(Theme.accentAmber)
                : (SystemStats.dnfUpdates === 0 ? glassBg.adaptiveAccent(Theme.accentEmerald) : root.glassTextMuted)
        }
    }

    Process {
        id: upgradeProc
        running: false
        command: ["kitty", "-e", "sh", "-c", "sudo dnf update --refresh -y; echo 'Done. Press Enter...'; read _"]
        onExited: SystemStats.refreshDnf()
    }

    MouseArea {
        id: dnfMouse
        anchors.fill: parent
        hoverEnabled: true
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        cursorShape: Qt.PointingHandCursor
        onClicked: mouse => {
            if (mouse.button === Qt.RightButton || SystemStats.dnfUpdates <= 0) {
                SystemStats.refreshDnf();
            } else if (!upgradeProc.running) {
                upgradeProc.running = true;
            }
        }
    }
}
