import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import "../theme"
import "../services"

PanelWindow {
    id: barWindow

    anchors {
        top: true
        left: true
        right: true
    }

    implicitHeight: 50
    exclusiveZone: 46
    color: "transparent"

    WlrLayershell.namespace: "quickshell:antigravity:bar"
    WlrLayershell.layer: WlrLayer.Top

    Item {
        anchors.fill: parent
        anchors.leftMargin: 16
        anchors.rightMargin: 16
        anchors.topMargin: 6

        // Center Island (Antigravity Dynamic Island)
        AntigravityIsland {
            id: centerIsland
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.verticalCenter: parent.verticalCenter
        }

        // Left Island (Workspaces, Active Window & Active Apps / System Tray)
        RowLayout {
            id: leftRow
            anchors.left: parent.left
            anchors.right: centerIsland.left
            anchors.rightMargin: 16
            anchors.verticalCenter: parent.verticalCenter
            spacing: 8

            WorkspacePill {
                id: wsPill
                screen: barWindow.screen
            }

            ActiveWindowPill {
                id: activeWinPill
                maxAllowedWidth: Math.max(60, leftRow.width - wsPill.width - (dockerPill.visible ? dockerPill.width + leftRow.spacing : 0) - (waPill.visible ? waPill.width + leftRow.spacing : 0) - (trayPill.visible ? trayPill.width + leftRow.spacing : 0) - leftRow.spacing - 12)
            }

            DockerPill {
                id: dockerPill
            }

            WhatsAppPill {
                id: waPill
            }

            SystemTrayPill {
                id: trayPill
                barWindow: barWindow
            }

            Item {
                Layout.fillWidth: true
            }
        }

        // Right Island (System Stats, Audio & Clock)
        Row {
            id: rightRow
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            spacing: 8

            FocusStatusPill {}
            SystemPill {}
            ClockPill {}
        }
    }
}
