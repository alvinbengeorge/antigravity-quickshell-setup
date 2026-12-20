import QtQuick
import Quickshell
import Quickshell.Wayland
import "../services"

PanelWindow {
    id: board

    visible: !ShellState.liteMode && (
        ShellState.desktopClockVisible
        || ShellState.desktopAntigravityVisible
        || ShellState.desktopPullRequestsVisible
        || ShellState.desktopJiraVisible
        || ShellState.desktopHabitsVisible
        || ShellState.desktopHnVisible
        || ShellState.desktopFocusVisible
    )

    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }

    color: "transparent"
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.namespace: "quickshell:desktop:widgets"
    WlrLayershell.layer: WlrLayer.Bottom
    WlrLayershell.keyboardFocus: habitsWidget.addingHabit ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None

    property int topZ: 10
    readonly property bool isDraggingAny: clockWidget.isDragging || agWidget.isDragging || prWidget.isDragging || jiraWidget.isDragging || habitsWidget.isDragging || hnWidget.isDragging || focusWidget.isDragging

    function bringToFront(w) {
        board.topZ += 1;
        w.z = board.topZ;
    }

    // Only capture pointer input on the visible widget cards (or full screen during active drag)
    mask: Region {
        Region {
            x: board.isDraggingAny ? 0 : (clockWidget.visible ? Math.round(clockWidget.x) : 0)
            y: board.isDraggingAny ? 0 : (clockWidget.visible ? Math.round(clockWidget.y) : 0)
            width: board.isDraggingAny ? Math.round(board.width) : (clockWidget.visible ? Math.round(clockWidget.width) : 0)
            height: board.isDraggingAny ? Math.round(board.height) : (clockWidget.visible ? Math.round(clockWidget.height) : 0)
        }
        Region {
            x: agWidget.visible ? Math.round(agWidget.x) : 0
            y: agWidget.visible ? Math.round(agWidget.y) : 0
            width: agWidget.visible ? Math.round(agWidget.width) : 0
            height: agWidget.visible ? Math.round(agWidget.height) : 0
        }
        Region {
            x: prWidget.visible ? Math.round(prWidget.x) : 0
            y: prWidget.visible ? Math.round(prWidget.y) : 0
            width: prWidget.visible ? Math.round(prWidget.width) : 0
            height: prWidget.visible ? Math.round(prWidget.height) : 0
        }
        Region {
            x: jiraWidget.visible ? Math.round(jiraWidget.x) : 0
            y: jiraWidget.visible ? Math.round(jiraWidget.y) : 0
            width: jiraWidget.visible ? Math.round(jiraWidget.width) : 0
            height: jiraWidget.visible ? Math.round(jiraWidget.height) : 0
        }
        Region {
            x: habitsWidget.visible ? Math.round(habitsWidget.x) : 0
            y: habitsWidget.visible ? Math.round(habitsWidget.y) : 0
            width: habitsWidget.visible ? Math.round(habitsWidget.width) : 0
            height: habitsWidget.visible ? Math.round(habitsWidget.height) : 0
        }
        Region {
            x: hnWidget.visible ? Math.round(hnWidget.x) : 0
            y: hnWidget.visible ? Math.round(hnWidget.y) : 0
            width: hnWidget.visible ? Math.round(hnWidget.width) : 0
            height: hnWidget.visible ? Math.round(hnWidget.height) : 0
        }
        Region {
            x: focusWidget.visible ? Math.round(focusWidget.x) : 0
            y: focusWidget.visible ? Math.round(focusWidget.y) : 0
            width: focusWidget.visible ? Math.round(focusWidget.width) : 0
            height: focusWidget.visible ? Math.round(focusWidget.height) : 0
        }
    }

    Item {
        id: stage
        anchors.fill: parent
        property real snapGuideX: -1
        property real snapGuideY: -1

        // Subtle snap alignment guides while dragging a widget
        Rectangle {
            visible: board.isDraggingAny && stage.snapGuideX >= 0
            x: stage.snapGuideX
            y: 0
            width: 1
            height: parent.height
            z: 999
            color: Qt.rgba(0.22, 0.74, 0.97, 0.75)
        }
        Rectangle {
            visible: board.isDraggingAny && stage.snapGuideY >= 0
            x: 0
            y: stage.snapGuideY
            width: parent.width
            height: 1
            z: 999
            color: Qt.rgba(0.22, 0.74, 0.97, 0.75)
        }
        Rectangle {
            visible: board.isDraggingAny
            anchors.fill: parent
            anchors.leftMargin: 48
            anchors.rightMargin: 48
            anchors.topMargin: 76
            anchors.bottomMargin: 48
            color: "transparent"
            border.color: Qt.rgba(1, 1, 1, 0.14)
            border.width: 1
            radius: 12
            z: 1
        }

        DesktopClock {
            id: clockWidget
            boardItem: stage
            onDragActivated: w => board.bringToFront(w)
        }

        AntigravityWidget {
            id: agWidget
            boardItem: stage
            onDragActivated: w => board.bringToFront(w)
        }

        PullRequestsWidget {
            id: prWidget
            boardItem: stage
            onDragActivated: w => board.bringToFront(w)
        }

        JiraWidget {
            id: jiraWidget
            boardItem: stage
            onDragActivated: w => board.bringToFront(w)
        }

        HabitTrackerWidget {
            id: habitsWidget
            boardItem: stage
            onDragActivated: w => board.bringToFront(w)
        }

        HackerNewsWidget {
            id: hnWidget
            boardItem: stage
            onDragActivated: w => board.bringToFront(w)
        }

        FocusTimerWidget {
            id: focusWidget
            boardItem: stage
            onDragActivated: w => board.bringToFront(w)
        }
    }
}
