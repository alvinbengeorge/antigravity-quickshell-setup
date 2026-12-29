import QtQuick
import QtQuick.Layouts
import "../theme"
import "../services"
import "../components"

Rectangle {
    id: recPill

    visible: CaptureService.isRecording
    height: 36
    radius: 18
    implicitWidth: visible ? (contentRow.implicitWidth + 20) : 0

    color: ShellState.appleGlassEnabled
        ? "transparent"
        : (ShellState.glassEnabled ? Qt.rgba(Theme.bgBase.r, Theme.bgBase.g, Theme.bgBase.b, 0.56) : Theme.bgPill)
    border.color: ShellState.glassEnabled ? "transparent" : Theme.accentRose
    border.width: ShellState.glassEnabled ? 0 : 1

    LiquidGlassSurface {
        id: glassBg
        radius: 18
        visible: ShellState.glassEnabled
        textProtection: true
        accentColor: Theme.accentRose
    }

    RowLayout {
        id: contentRow
        anchors.centerIn: parent
        spacing: 6

        Rectangle {
            width: 8
            height: 8
            radius: 4
            color: glassBg.adaptiveAccent(Theme.accentRose)
        }

        Text {
            text: "REC " + CaptureService.formatElapsed(CaptureService.recordingSeconds)
            font.family: Theme.fontMono
            font.pixelSize: 10
            font.bold: true
            color: glassBg.adaptiveAccent(Theme.accentRose)
        }
    }

    MouseArea {
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        onClicked: mouse => {
            if (mouse.button === Qt.RightButton) {
                CaptureService.lastCaptureType = "video";
                CaptureService.openLastFolder();
            } else {
                CaptureService.stopRecording();
            }
        }
    }
}
