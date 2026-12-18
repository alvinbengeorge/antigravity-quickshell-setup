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
    border.color: ShellState.glassEnabled ? "transparent" : (mouseArea.containsMouse ? Theme.accentEmerald : (WhatsAppService.status === "ready" && WhatsAppService.unreadCount > 0 ? Theme.accentEmerald : Theme.borderDim))
    border.width: ShellState.glassEnabled ? 0 : 1

    LiquidGlassSurface {
        id: glassBg
        radius: root.radius
        visible: ShellState.glassEnabled
        textProtection: true
        accentColor: WhatsAppService.unreadCount > 0 ? Theme.accentEmerald : Theme.accentCyan
        hovered: mouseArea.containsMouse
    }

    Behavior on color { ColorAnimation { duration: 150 } }
    Behavior on border.color { ColorAnimation { duration: 150 } }

    readonly property color statusColor: {
        if (WhatsAppService.status === "ready") return "#25D366";
        if (WhatsAppService.status === "qr_ready") return Theme.accentCyan;
        if (WhatsAppService.status === "reconnecting" || WhatsAppService.status === "initializing" || WhatsAppService.status === "starting" || WhatsAppService.status === "loading") return Theme.accentSky;
        if (WhatsAppService.status === "disconnected" || WhatsAppService.status === "stopped") return Theme.accentAmber;
        if (WhatsAppService.status === "offline" || WhatsAppService.status === "failed" || WhatsAppService.status === "error") return Theme.accentRose;
        return root.glassTextMuted;
    }

    implicitWidth: contentRow.implicitWidth + 20

    RowLayout {
        id: contentRow
        anchors.centerIn: parent
        spacing: 6

        // WhatsApp Icon
        Icon {
            name: "whatsapp"
            size: 14
            color: root.statusColor
        }

        // Status indicator dot
        Rectangle {
            width: 6
            height: 6
            radius: 3
            color: root.statusColor
        }

        // Status label / Unread Counter
        Text {
            text: {
                if (WhatsAppService.status === "ready") {
                    return WhatsAppService.unreadCount > 0 ? (WhatsAppService.unreadCount + " new") : "WA";
                }
                if (WhatsAppService.status === "qr_ready") return "QR";
                if (WhatsAppService.status === "reconnecting" || WhatsAppService.status === "initializing" || WhatsAppService.status === "starting" || WhatsAppService.status === "loading") return "CONN...";
                if (WhatsAppService.status === "disconnected" || WhatsAppService.status === "stopped") return "OFF";
                if (WhatsAppService.status === "failed") return "FAIL";
                if (WhatsAppService.status === "offline" || WhatsAppService.status === "error") return "DOWN";
                return "...";
            }
            font.family: Theme.fontMono
            font.pixelSize: 11
            font.bold: true
            color: (WhatsAppService.status === "ready" && WhatsAppService.unreadCount === 0) ? root.glassTextPrimary : root.statusColor
        }

        // Contact info on hover
        Text {
            visible: mouseArea.containsMouse && WhatsAppService.status === "ready"
            text: WhatsAppService.userName
            font.family: Theme.fontFamily
            font.pixelSize: 10
            color: root.glassTextMuted
            elide: Text.ElideRight
            Layout.maximumWidth: 70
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
                ShellState.toggleWhatsApp();
            } else if (mouse.button === Qt.RightButton) {
                WhatsAppService.refresh();
            }
        }
    }
}
