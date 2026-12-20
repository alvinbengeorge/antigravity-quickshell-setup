import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import "../theme"
import "../services"
import "../components"

DraggableWidget {
    id: root

    widgetKey: "habits"
    cardWidth: 330
    fixedHeight: 268
    cardPadding: 12
    cardRadius: 16
    accentColor: Theme.accentEmerald
    defaultX: 430
    defaultY: 76

    visible: !ShellState.liteMode && ShellState.desktopHabitsVisible

    readonly property string habitsPath: Quickshell.env("HOME") + "/.local/state/quickshell/user/habits.json"
    property var habits: [
        { id: "deepwork", name: "Deep Work", done: {} },
        { id: "workout",  name: "Workout",   done: {} },
        { id: "reading",  name: "Read 20m",  done: {} },
        { id: "hydrate",  name: "Hydrate",   done: {} }
    ]
    property bool addingHabit: false

    function dateKey(daysAgo) {
        const d = new Date();
        d.setDate(d.getDate() - daysAgo);
        const y = d.getFullYear();
        const m = String(d.getMonth() + 1).padStart(2, "0");
        const day = String(d.getDate()).padStart(2, "0");
        return `${y}-${m}-${day}`;
    }

    function streakFor(habit) {
        const done = habit.done || {};
        let s = 0;
        // Start from today if checked, otherwise yesterday
        let start = done[dateKey(0)] ? 0 : 1;
        for (let i = start; i < 30; i++) {
            if (done[dateKey(i)]) s++;
            else break;
        }
        return s;
    }

    function toggleToday(idx) {
        const today = dateKey(0);
        const copy = habits.slice();
        const h = Object.assign({}, copy[idx]);
        const doneCopy = Object.assign({}, h.done || {});
        doneCopy[today] = !doneCopy[today];
        h.done = doneCopy;
        copy[idx] = h;
        habits = copy;
        saveHabits();
    }

    function addHabit(title) {
        const clean = String(title || "").trim();
        if (!clean) return;
        const copy = habits.slice();
        copy.push({ id: "h_" + Date.now(), name: clean, done: {} });
        habits = copy;
        saveHabits();
    }

    function removeHabit(idx) {
        const copy = habits.slice();
        copy.splice(idx, 1);
        habits = copy;
        saveHabits();
    }

    function saveHabits() {
        const payload = JSON.stringify({ habits: root.habits }, null, 2);
        Quickshell.execDetached([
            "sh", "-c",
            "mkdir -p \"$(dirname \"$1\")\" && printf '%s' \"$2\" > \"$1\"",
            "_", root.habitsPath, payload
        ]);
    }

    Process {
        id: habitLoader
        running: true
        command: ["cat", root.habitsPath]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const data = JSON.parse(text.trim());
                    if (data && Array.isArray(data.habits)) {
                        root.habits = data.habits;
                    }
                } catch(e) {}
            }
        }
    }

    ColumnLayout {
        width: parent.width
        height: parent.height
        spacing: 8

        // Header
        RowLayout {
            Layout.fillWidth: true
            spacing: 6

            Rectangle {
                width: 26
                height: 26
                radius: 13
                color: (ShellState.plasticEnabled || ShellState.materialEnabled) ? "transparent" : Qt.rgba(Theme.accentEmerald.r, Theme.accentEmerald.g, Theme.accentEmerald.b, 0.14)
                border.color: (ShellState.plasticEnabled || ShellState.materialEnabled) ? "transparent" : Theme.accentEmerald
                border.width: (ShellState.plasticEnabled || ShellState.materialEnabled) ? 0 : 1

                MaterialShape {
                    anchors.fill: parent
                    visible: ShellState.materialEnabled
                    shapeType: "clover"
                    fillColor: Theme.m3SecondaryContainer
                }

                LiquidGlassSurface {
                    radius: 13
                    visible: ShellState.plasticEnabled && !ShellState.materialEnabled
                    lightBackdrop: root.lightBackdrop
                    accentColor: Theme.accentEmerald
                    showShadow: false
                }

                Icon {
                    anchors.centerIn: parent
                    name: "check"
                    size: 12
                    color: ShellState.materialEnabled
                        ? Theme.m3OnSecondaryContainer
                        : (root.lightBackdrop ? Qt.darker(Theme.accentEmerald, 2.0) : Theme.accentEmerald)
                }
            }

            ColumnLayout {
                spacing: 0
                Text {
                    text: "DAILY HABITS"
                    font.family: Theme.fontFamily
                    font.pixelSize: 11
                    font.bold: true
                    color: root.glassTextPrimary
                }
                Text {
                    text: {
                        const today = root.dateKey(0);
                        let count = 0;
                        for (let i = 0; i < root.habits.length; i++) {
                            if (root.habits[i].done && root.habits[i].done[today]) count++;
                        }
                        return `${count}/${root.habits.length} done today`;
                    }
                    font.family: Theme.fontMono
                    font.pixelSize: 8
                    color: root.glassTextMuted
                }
            }

            Item { Layout.fillWidth: true }

            // + Add Habit button
            Rectangle {
                width: 22
                height: 22
                radius: 11
                color: addBtnMouse.containsMouse ? root.glassInnerCardHoverBg : root.glassPillBg
                border.color: root.glassPillBorder
                border.width: 1

                Icon {
                    anchors.centerIn: parent
                    name: root.addingHabit ? "x" : "plus"
                    size: 11
                    color: root.glassTextPrimary
                }

                MouseArea {
                    id: addBtnMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        root.addingHabit = !root.addingHabit;
                        if (root.addingHabit) newHabitInput.forceActiveFocus();
                    }
                }
            }
        }

        // Inline Add Input
        Rectangle {
            Layout.fillWidth: true
            height: root.addingHabit ? 28 : 0
            visible: root.addingHabit
            radius: 8
            color: root.glassInnerCardBg
            border.color: Theme.accentEmerald
            border.width: 1

            TextInput {
                id: newHabitInput
                anchors.fill: parent
                anchors.leftMargin: 8
                anchors.rightMargin: 8
                verticalAlignment: TextInput.AlignVCenter
                font.family: Theme.fontFamily
                font.pixelSize: 11
                color: root.glassTextPrimary
                clip: true
                focus: root.addingHabit
                onVisibleChanged: {
                    if (visible) Qt.callLater(() => newHabitInput.forceActiveFocus());
                }
                Keys.onEscapePressed: root.addingHabit = false
                onAccepted: {
                    root.addHabit(text);
                    text = "";
                    root.addingHabit = false;
                }
            }

            Text {
                anchors.verticalCenter: parent.verticalCenter
                anchors.left: parent.left
                anchors.leftMargin: 8
                text: "New habit & press Enter..."
                font.family: Theme.fontFamily
                font.pixelSize: 10
                color: root.glassTextMuted
                visible: newHabitInput.text.length === 0
            }
        }

        // Habit List
        ListView {
            Layout.fillWidth: true
            Layout.fillHeight: true
            clip: true
            spacing: ShellState.materialEnabled ? 3 : 6
            model: root.habits

            delegate: Rectangle {
                required property var modelData
                required property int index
                readonly property int _cnt: ListView.view ? ListView.view.count : 1
                width: ListView.view.width
                height: 38
                topLeftRadius: ShellState.materialEnabled ? (index === 0 ? Theme.m3RadiusInner : Theme.m3RadiusSmall) : 10
                topRightRadius: ShellState.materialEnabled ? (index === 0 ? Theme.m3RadiusInner : Theme.m3RadiusSmall) : 10
                bottomLeftRadius: ShellState.materialEnabled ? (index === _cnt - 1 ? Theme.m3RadiusInner : Theme.m3RadiusSmall) : 10
                bottomRightRadius: ShellState.materialEnabled ? (index === _cnt - 1 ? Theme.m3RadiusInner : Theme.m3RadiusSmall) : 10
                color: {
                    const todayDone = modelData.done && modelData.done[root.dateKey(0)];
                    if (ShellState.materialEnabled && todayDone) return Theme.m3SecondaryContainer;
                    return hMouse.containsMouse ? root.glassInnerCardHoverBg : root.glassInnerCardBg;
                }
                border.color: {
                    const todayDone = modelData.done && modelData.done[root.dateKey(0)];
                    if (ShellState.materialEnabled) return "transparent";
                    return todayDone ? Qt.rgba(Theme.accentEmerald.r, Theme.accentEmerald.g, Theme.accentEmerald.b, 0.50) : root.glassInnerCardBorder;
                }
                border.width: ShellState.materialEnabled ? 0 : 1

                readonly property bool todayDone: !!(modelData.done && modelData.done[root.dateKey(0)])
                readonly property int streak: root.streakFor(modelData)

                MouseArea {
                    id: hMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.toggleToday(index)
                }

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 8
                    anchors.rightMargin: 8
                    spacing: 8

                    // Today Check Circle
                    Rectangle {
                        width: 18
                        height: 18
                        radius: 9
                        color: todayDone ? Theme.accentEmerald : "transparent"
                        border.color: todayDone ? Theme.accentEmerald : root.glassTextMuted
                        border.width: 1.5

                        Icon {
                            anchors.centerIn: parent
                            name: "check"
                            size: 10
                            color: "#0F172A"
                            visible: todayDone
                        }
                    }

                    Text {
                        text: modelData.name || "Habit"
                        font.family: Theme.fontFamily
                        font.pixelSize: 11
                        font.bold: todayDone
                        color: root.glassTextPrimary
                        elide: Text.ElideRight
                        Layout.fillWidth: true
                    }

                    // 7-Day Dot Grid (oldest -> today)
                    Row {
                        spacing: 3
                        Repeater {
                            model: 7
                            delegate: Rectangle {
                                required property int index
                                readonly property int daysAgo: 6 - index
                                readonly property bool filled: !!(modelData.done && modelData.done[root.dateKey(daysAgo)])
                                width: 6
                                height: 6
                                radius: 3
                                color: filled
                                    ? (root.lightBackdrop ? Qt.darker(Theme.accentEmerald, 1.4) : Theme.accentEmerald)
                                    : (root.lightBackdrop ? Qt.rgba(0.06, 0.09, 0.16, 0.16) : Qt.rgba(1, 1, 1, 0.16))
                            }
                        }
                    }

                    // Streak Badge
                    Text {
                        text: `${streak}d`
                        font.family: Theme.fontMono
                        font.pixelSize: 9
                        font.bold: true
                        color: streak > 0
                            ? (root.lightBackdrop ? Qt.darker(Theme.accentAmber, 1.9) : Theme.accentAmber)
                            : root.glassTextMuted
                    }

                    // Delete on hover
                    Rectangle {
                        width: 16
                        height: 16
                        radius: 8
                        visible: hMouse.containsMouse || delMouse.containsMouse
                        color: delMouse.containsMouse ? Qt.rgba(Theme.accentRose.r, Theme.accentRose.g, Theme.accentRose.b, 0.25) : "transparent"

                        Icon {
                            anchors.centerIn: parent
                            name: "x"
                            size: 9
                            color: delMouse.containsMouse ? Theme.accentRose : root.glassTextMuted
                        }

                        MouseArea {
                            id: delMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.removeHabit(index)
                        }
                    }
                }
            }
        }
    }
}
