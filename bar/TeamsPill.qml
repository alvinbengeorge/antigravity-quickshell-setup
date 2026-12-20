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
    border.color: ShellState.glassEnabled ? "transparent" : (mouseArea.containsMouse ? Theme.accentSky : (TeamsService.status === "ready" && TeamsService.unreadCount > 0 ? Theme.accentSky : Theme.borderDim))
    border.width: ShellState.glassEnabled ? 0 : 1

    LiquidGlassSurface {
        id: glassBg
        radius: root.radius
        visible: ShellState.glassEnabled
        textProtection: true
        accentColor: TeamsService.unreadCount > 0 ? Theme.accentSky : Theme.accentViolet
        hovered: mouseArea.containsMouse
    }

    Behavior on color { ColorAnimation { duration: 150 } }
    Behavior on border.color { ColorAnimation { duration: 150 } }

    readonly property color statusColor: {
        if (TeamsService.status === "ready") return TeamsService.unreadCount > 0 ? Theme.accentSky : Theme.accentEmerald;
        if (TeamsService.status === "graph_only") return Theme.accentCyan;
        if (TeamsService.status === "expired" || TeamsService.status === "unauthenticated") return Theme.accentAmber;
        return root.glassTextMuted;
    }

    implicitWidth: contentRow.implicitWidth + 18

    MouseArea {
        id: mouseArea
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        onClicked: mouse => {
            if (mouse.button === Qt.RightButton) {
                TeamsService.refresh();
            } else {
                ShellState.toggleTeams();
            }
        }
    }

    RowLayout {
        id: contentRow
        anchors.centerIn: parent
        spacing: 6

        Icon {
            name: "message-square"
            size: 13
            color: glassBg.adaptiveAccent(root.statusColor)
        }

        Rectangle {
            width: 6
            height: 6
            radius: 3
            color: glassBg.adaptiveAccent(root.statusColor)
        }

        Text {
            text: {
                if (TeamsService.unreadCount > 0) return `${TeamsService.unreadCount} new`;
                if (TeamsService.status === "ready") return "Teams";
                if (TeamsService.status === "graph_only") return `${TeamsService.chats.length} chats`;
                if (TeamsService.status === "checking") return "...";
                return "Teams";
            }
            font.family: Theme.fontMono
            font.pixelSize: 11
            font.bold: TeamsService.unreadCount > 0
            color: TeamsService.unreadCount > 0
                ? glassBg.adaptiveAccent(Theme.accentSky)
                : (TeamsService.status === "ready" || TeamsService.status === "graph_only" ? root.glassTextPrimary : root.glassTextMuted)
        }
    }
}
