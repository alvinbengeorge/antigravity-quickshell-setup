import QtQuick
import QtQuick.Layouts
import Quickshell
import "../theme"
import "../services"
import "../components"

Rectangle {
    id: root
    readonly property bool lightBackdrop: glassBg.autoLightBackdrop
    readonly property color glassTextPrimary: lightBackdrop ? "#0F172A" : Theme.textPrimary
    height: 34
    radius: height / 2
    color: ShellState.appleGlassEnabled ? "transparent" : (ShellState.glassEnabled ? Qt.rgba(Theme.bgBase.r, Theme.bgBase.g, Theme.bgBase.b, 0.48) : Theme.bgPill)
    border.color: ShellState.glassEnabled ? "transparent" : (BatteryService.isCharging ? Theme.accentEmerald : (BatteryService.percentage <= 20 ? Theme.accentRose : Theme.borderDim))
    border.width: ShellState.glassEnabled ? 0 : 1

    LiquidGlassSurface {
        id: glassBg
        radius: root.radius
        visible: ShellState.glassEnabled
        textProtection: true
        accentColor: BatteryService.isCharging ? Theme.accentEmerald : (BatteryService.percentage <= 20 ? Theme.accentRose : Theme.accentCyan)
        hovered: batPillMouse.containsMouse
        pressed: batPillMouse.pressed
    }

    visible: BatteryService.available

    implicitWidth: batRow.implicitWidth + 20

    MouseArea {
        id: batPillMouse
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        onClicked: (mouse) => {
            if (mouse.button === Qt.RightButton) {
                BatteryService.openPowerStatistics();
            } else {
                BatteryService.cycleDisplayMode();
            }
        }
    }

    RowLayout {
        id: batRow
        anchors.centerIn: parent
        spacing: 6

        Icon {
            name: BatteryService.isCharging ? "battery-charging" : (BatteryService.percentage <= 20 ? "battery-warning" : "battery")
            size: 14
            color: BatteryService.isCharging ? glassBg.adaptiveAccent(Theme.accentEmerald) : (BatteryService.percentage <= 20 ? glassBg.adaptiveAccent(Theme.accentRose) : (BatteryService.percentage <= 40 ? glassBg.adaptiveAccent(Theme.accentAmber) : root.glassTextPrimary))
        }

        Text {
            text: BatteryService.displayText
            font.family: Theme.fontMono
            font.pixelSize: 11
            color: BatteryService.isCharging ? glassBg.adaptiveAccent(Theme.accentEmerald) : (BatteryService.percentage <= 20 ? glassBg.adaptiveAccent(Theme.accentRose) : (BatteryService.percentage <= 40 ? glassBg.adaptiveAccent(Theme.accentAmber) : root.glassTextPrimary))
        }
    }
}
