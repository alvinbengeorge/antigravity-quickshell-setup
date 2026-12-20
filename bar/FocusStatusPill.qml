import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import "../theme"
import "../services"
import "../components"

Rectangle {
    id: focusPill

    readonly property bool timedDndActive: NotificationService.dnd && NotificationService.dndRemainingMinutes > 0
    readonly property bool timerActive: ShellState.focusTimerRunning && ShellState.focusTimerRemainingSec > 0
    readonly property bool shouldShow: timedDndActive || timerActive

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
    border.color: ShellState.glassEnabled ? "transparent" : Theme.accentAmber
    border.width: ShellState.glassEnabled ? 0 : 1

    LiquidGlassSurface {
        id: glassBg
        radius: 18
        visible: ShellState.glassEnabled
        textProtection: true
        accentColor: Theme.accentAmber
    }

    RowLayout {
        id: contentRow
        anchors.centerIn: parent
        spacing: 7

        // Timed DND Countdown
        RowLayout {
            visible: focusPill.timedDndActive
            spacing: 4
            Text {
                text: "󰂛"
                font.family: Theme.fontMono
                font.pixelSize: 12
                color: glassBg.adaptiveAccent(Theme.accentAmber)
            }
            Text {
                text: `${NotificationService.dndRemainingMinutes}m`
                font.family: Theme.fontMono
                font.pixelSize: 10
                font.bold: true
                color: glassBg.adaptiveAccent(Theme.accentAmber)
            }
        }

        // Focus Timer Countdown
        RowLayout {
            visible: focusPill.timerActive
            spacing: 5

            MaterialShape {
                width: 11
                height: 11
                visible: ShellState.materialEnabled
                shapeType: ShellState.focusTimerPaused ? "squircle" : "cookie12"
                fillColor: ShellState.focusTimerPaused ? Theme.accentAmber : Theme.accentCyan
                RotationAnimator on rotationDeg {
                    from: 0; to: 360
                    duration: 9000
                    loops: Animation.Infinite
                    running: ShellState.materialEnabled && focusPill.timerActive && !ShellState.focusTimerPaused
                }
            }

            Text {
                visible: !ShellState.materialEnabled
                text: ShellState.focusTimerPaused ? "󰏤" : "󱎫"
                font.family: Theme.fontMono
                font.pixelSize: 12
                color: glassBg.adaptiveAccent(ShellState.focusTimerPaused ? Theme.accentAmber : Theme.accentCyan)
            }
            Text {
                text: focusPill.formatTimer(ShellState.focusTimerRemainingSec)
                font.family: Theme.fontMono
                font.pixelSize: 10
                font.bold: true
                color: glassBg.adaptiveAccent(ShellState.focusTimerPaused ? Theme.accentAmber : Theme.accentCyan)
            }
        }
    }

    MouseArea {
        anchors.fill: parent
        cursorShape: Qt.PointingHandCursor
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        onClicked: mouse => {
            if (mouse.button === Qt.RightButton && focusPill.timerActive) {
                ShellState.toggleFocusTimerPause();
            } else if (focusPill.timerActive) {
                ShellState.desktopFocusVisible = true;
            } else {
                ShellState.toggleControlCenter("notifications");
            }
        }
    }
}
