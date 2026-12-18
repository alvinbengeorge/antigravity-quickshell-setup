import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import "../theme"
import "../services"
import "../components"

Rectangle {
    id: focusPill

    property bool micActive: false
    readonly property bool timedDndActive: NotificationService.dnd && NotificationService.dndRemainingMinutes > 0
    readonly property bool timerActive: ShellState.focusTimerRunning && ShellState.focusTimerRemainingSec > 0
    readonly property bool shouldShow: micActive || timedDndActive || timerActive

    function formatTimer(sec) {
        const m = Math.floor(sec / 60);
        const s = sec % 60;
        return `${m}:${s < 10 ? "0" + s : s}`;
    }

    visible: shouldShow
    height: 36
    radius: 18
    implicitWidth: shouldShow ? (contentRow.implicitWidth + 20) : 0

    color: ShellState.appleGlassEnabled ? "transparent" : (ShellState.glassEnabled ? Qt.rgba(Theme.bgBase.r, Theme.bgBase.g, Theme.bgBase.b, 0.48) : Theme.bgPill)
    border.color: ShellState.glassEnabled ? "transparent" : (micActive ? Theme.accentRose : Theme.accentAmber)
    border.width: ShellState.glassEnabled ? 0 : 1

    LiquidGlassSurface {
        id: glassBg
        radius: 18
        visible: ShellState.glassEnabled
        textProtection: true
        accentColor: focusPill.micActive ? Theme.accentRose : Theme.accentAmber
    }

    Process {
        id: micCheckProc
        running: false
        command: ["sh", "-c", "pactl list source-outputs 2>/dev/null | grep -E 'application\\.name|node\\.name' | grep -viE 'parec|cava|easyeffects' | head -n 1"]
        stdout: StdioCollector {
            onStreamFinished: {
                focusPill.micActive = text.trim().length > 0;
            }
        }
    }

    Timer {
        interval: 2500
        running: true
        repeat: true
        triggeredOnStart: true
        onTriggered: {
            if (!micCheckProc.running) micCheckProc.running = true;
        }
    }

    RowLayout {
        id: contentRow
        anchors.centerIn: parent
        spacing: 7

        // Live Mic Indicator
        RowLayout {
            visible: focusPill.micActive
            spacing: 5
            Rectangle {
                width: 7
                height: 7
                radius: 3.5
                color: Theme.accentRose
                SequentialAnimation on opacity {
                    loops: Animation.Infinite
                    running: focusPill.micActive
                    NumberAnimation { to: 0.3; duration: 650 }
                    NumberAnimation { to: 1.0; duration: 650 }
                }
            }
            Text {
                text: "MIC"
                font.family: Theme.fontMono
                font.pixelSize: 10
                font.bold: true
                color: Theme.accentRose
            }
        }

        // Timed DND Countdown
        RowLayout {
            visible: focusPill.timedDndActive
            spacing: 4
            Text {
                text: "󰂛"
                font.family: Theme.fontMono
                font.pixelSize: 12
                color: Theme.accentAmber
            }
            Text {
                text: `${NotificationService.dndRemainingMinutes}m`
                font.family: Theme.fontMono
                font.pixelSize: 10
                font.bold: true
                color: Theme.accentAmber
            }
        }

        // Focus Timer Countdown
        RowLayout {
            visible: focusPill.timerActive
            spacing: 4
            Text {
                text: "󱎫"
                font.family: Theme.fontMono
                font.pixelSize: 12
                color: Theme.accentCyan
            }
            Text {
                text: focusPill.formatTimer(ShellState.focusTimerRemainingSec)
                font.family: Theme.fontMono
                font.pixelSize: 10
                font.bold: true
                color: Theme.accentCyan
            }
        }
    }

    MouseArea {
        anchors.fill: parent
        cursorShape: Qt.PointingHandCursor
        onClicked: ShellState.toggleControlCenter("notifications")
    }
}
