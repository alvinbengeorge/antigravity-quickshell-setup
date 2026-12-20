import QtQuick
import QtQuick.Layouts
import "../theme"
import "../services"
import "../components"

DraggableWidget {
    id: root

    widgetKey: "focus"
    cardWidth: 268
    fixedHeight: 304
    cardPadding: 14
    cardRadius: 16
    accentColor: root.isBreak ? Theme.accentEmerald : Theme.accentCyan
    readonly property color adaptiveAccent: root.lightBackdrop ? Qt.darker(root.accentColor, 2.1) : root.accentColor
    readonly property color adaptiveAmber: root.lightBackdrop ? Qt.darker(Theme.accentAmber, 2.2) : Theme.accentAmber
    readonly property color adaptiveEmerald: root.lightBackdrop ? Qt.darker(Theme.accentEmerald, 2.1) : Theme.accentEmerald
    readonly property color softSurface: root.lightBackdrop ? Qt.rgba(0.06, 0.09, 0.16, 0.08) : Qt.rgba(1, 1, 1, 0.06)
    readonly property color softHover: root.lightBackdrop ? Qt.rgba(0.06, 0.09, 0.16, 0.15) : Qt.rgba(1, 1, 1, 0.12)
    readonly property color softBorder: root.lightBackdrop ? Qt.rgba(0.06, 0.09, 0.16, 0.22) : Qt.rgba(1, 1, 1, 0.12)
    defaultX: 780
    defaultY: 76

    visible: !ShellState.liteMode && ShellState.desktopFocusVisible

    readonly property bool isRunning: ShellState.focusTimerRunning && ShellState.focusTimerRemainingSec > 0
    readonly property bool isPaused: ShellState.focusTimerPaused
    readonly property bool isBreak: ShellState.focusTimerLabel === "Break"
    readonly property int displaySec: root.isRunning ? ShellState.focusTimerRemainingSec : root.selectedPresetSec
    readonly property int totalSec: root.isRunning ? Math.max(1, ShellState.focusTimerTotalSec) : root.selectedPresetSec
    readonly property real progress: root.isRunning ? Math.max(0, Math.min(1, root.displaySec / root.totalSec)) : 1.0

    property int selectedPresetSec: 1500
    property string selectedPresetLabel: "Focus"

    readonly property var presets: [
        { sec: 900,  text: "15m", label: "Focus" },
        { sec: 1500, text: "25m", label: "Focus" },
        { sec: 2700, text: "45m", label: "Focus" },
        { sec: 300,  text: "5m",  label: "Break" }
    ]

    function formatClock(sec) {
        const s = Math.max(0, Math.floor(sec));
        const m = Math.floor(s / 60);
        const r = s % 60;
        return `${m < 10 ? "0" + m : m}:${r < 10 ? "0" + r : r}`;
    }

    onProgressChanged: ringCanvas.requestPaint()
    onIsRunningChanged: ringCanvas.requestPaint()
    onIsPausedChanged: ringCanvas.requestPaint()
    onIsBreakChanged: ringCanvas.requestPaint()
    onLightBackdropChanged: ringCanvas.requestPaint()

    ColumnLayout {
        anchors.fill: parent
        spacing: 10

        // Header
        RowLayout {
            Layout.fillWidth: true
            spacing: 7

            // Header badge (MaterialShape in Material mode, clean icon badge otherwise)
            Item {
                width: 22
                height: 22

                MaterialShape {
                    anchors.fill: parent
                    visible: ShellState.materialEnabled
                    shapeType: "cookie8"
                    fillColor: root.isBreak ? Theme.m3SecondaryContainer : Theme.m3PrimaryContainer
                }

                Rectangle {
                    anchors.fill: parent
                    radius: 7
                    visible: !ShellState.materialEnabled
                    color: Qt.rgba(root.adaptiveAccent.r, root.adaptiveAccent.g, root.adaptiveAccent.b, root.lightBackdrop ? 0.14 : 0.16)
                    border.color: Qt.rgba(root.adaptiveAccent.r, root.adaptiveAccent.g, root.adaptiveAccent.b, root.lightBackdrop ? 0.45 : 0.35)
                    border.width: 1
                }

                Icon {
                    anchors.centerIn: parent
                    name: "clock"
                    size: 12
                    color: ShellState.materialEnabled
                        ? (root.isBreak ? Theme.m3OnSecondaryContainer : Theme.m3OnPrimaryContainer)
                        : root.adaptiveAccent
                }
            }

            ColumnLayout {
                Layout.fillWidth: true
                spacing: 0

                Text {
                    text: "FOCUS TIMER"
                    font.family: Theme.fontMono
                    font.pixelSize: 10
                    font.bold: true
                    color: root.glassTextMuted
                }
            }

            // Auto-DND toggle chip
            Rectangle {
                height: 20
                implicitWidth: dndChipRow.implicitWidth + 10
                radius: 10
                color: ShellState.focusAutoDnd
                    ? (ShellState.materialEnabled
                        ? Theme.m3SecondaryContainer
                        : Qt.rgba(root.adaptiveAmber.r, root.adaptiveAmber.g, root.adaptiveAmber.b, root.lightBackdrop ? 0.16 : 0.20))
                    : (ShellState.materialEnabled ? Theme.m3SurfaceHigh : root.softSurface)
                border.color: ShellState.materialEnabled
                    ? "transparent"
                    : (ShellState.focusAutoDnd ? Qt.rgba(root.adaptiveAmber.r, root.adaptiveAmber.g, root.adaptiveAmber.b, 0.55) : root.softBorder)
                border.width: ShellState.materialEnabled ? 0 : 1

                RowLayout {
                    id: dndChipRow
                    anchors.centerIn: parent
                    spacing: 3
                    Icon {
                        name: ShellState.focusAutoDnd ? "bell-off" : "bell"
                        size: 9
                        color: ShellState.focusAutoDnd
                            ? (ShellState.materialEnabled ? Theme.m3OnSecondaryContainer : root.adaptiveAmber)
                            : root.glassTextMuted
                    }
                    Text {
                        text: "DND"
                        font.family: Theme.fontMono
                        font.pixelSize: 8
                        font.bold: true
                        color: ShellState.focusAutoDnd
                            ? (ShellState.materialEnabled ? Theme.m3OnSecondaryContainer : root.adaptiveAmber)
                            : root.glassTextMuted
                    }
                }

                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: ShellState.focusAutoDnd = !ShellState.focusAutoDnd
                }
            }
        }

        // Centerpiece: Scalloped Cookie + Circular Arc Progress Ring
        Item {
            Layout.alignment: Qt.AlignHCenter
            width: 146
            height: 146

            // Material 3 Expressive scalloped backdrop (strictly in Material mode)
            MaterialShape {
                id: cookieBg
                anchors.centerIn: parent
                visible: ShellState.materialEnabled
                width: Math.round(130 * (0.86 + 0.14 * root.progress))
                height: width
                shapeType: root.isPaused ? "squircle" : "cookie12"
                fillColor: root.isBreak
                    ? Theme.m3SecondaryContainer
                    : (root.isPaused ? Theme.m3SurfaceHighest : Theme.m3PrimaryContainer)
                opacity: 0.90

                Behavior on width { NumberAnimation { duration: 400; easing.type: Easing.OutCubic } }

                RotationAnimator on rotationDeg {
                    from: 0; to: 360
                    duration: 28000
                    loops: Animation.Infinite
                    running: ShellState.materialEnabled && root.isRunning && !root.isPaused
                }
            }

            // Crisp Progress Arc Ring (all 4 modes)
            Canvas {
                id: ringCanvas
                anchors.fill: parent
                renderTarget: Canvas.FramebufferObject
                Component.onCompleted: requestPaint()

                onPaint: {
                    const ctx = getContext("2d");
                    const w = width;
                    const h = height;
                    if (w <= 1 || h <= 1) return;
                    ctx.clearRect(0, 0, w, h);

                    const cx = w / 2;
                    const cy = h / 2;
                    const r = (Math.min(w, h) / 2) - 8;
                    const start = -Math.PI / 2;
                    const sweep = Math.PI * 2 * root.progress;

                    // Track circle
                    ctx.beginPath();
                    ctx.arc(cx, cy, r, 0, Math.PI * 2);
                    ctx.strokeStyle = ShellState.materialEnabled
                        ? "rgba(255,255,255,0.16)"
                        : (root.lightBackdrop ? "rgba(15,23,42,0.14)" : "rgba(255,255,255,0.12)");
                    ctx.lineWidth = ShellState.materialEnabled ? 6 : 5;
                    ctx.stroke();

                    // Active progress arc
                    if (root.progress > 0.001) {
                        ctx.beginPath();
                        ctx.arc(cx, cy, r, start, start + sweep, false);
                        ctx.lineCap = "round";
                        const col = root.isPaused
                            ? root.adaptiveAmber
                            : (root.isBreak ? root.adaptiveEmerald : root.adaptiveAccent);
                        ctx.strokeStyle = col.toString();
                        ctx.lineWidth = ShellState.materialEnabled ? 6 : 5;
                        ctx.stroke();
                    }
                }
            }

            // Time Readout inside Ring
            ColumnLayout {
                anchors.centerIn: parent
                spacing: 1

                Text {
                    Layout.alignment: Qt.AlignHCenter
                    text: root.formatClock(root.displaySec)
                    font.family: Theme.fontMono
                    font.pixelSize: 28
                    font.bold: true
                    color: ShellState.materialEnabled
                        ? (root.isBreak ? Theme.m3OnSecondaryContainer : (root.isPaused ? root.glassTextPrimary : Theme.m3OnPrimaryContainer))
                        : root.glassTextPrimary
                }

                Text {
                    Layout.alignment: Qt.AlignHCenter
                    text: !root.isRunning
                        ? root.selectedPresetLabel.toUpperCase()
                        : (root.isPaused ? "PAUSED" : ShellState.focusTimerLabel.toUpperCase())
                    font.family: Theme.fontMono
                    font.pixelSize: 9
                    font.bold: true
                    color: ShellState.materialEnabled
                        ? (root.isBreak ? Theme.m3OnSecondaryContainer : Theme.m3OnPrimaryContainer)
                        : (root.isPaused ? root.adaptiveAmber : root.adaptiveAccent)
                    opacity: 0.85
                }
            }
        }

        // Preset Duration Chips (M3 connected corners in Material mode)
        RowLayout {
            Layout.fillWidth: true
            spacing: ShellState.materialEnabled ? 3 : 6

            Repeater {
                model: root.presets

                delegate: Rectangle {
                    required property var modelData
                    required property int index
                    readonly property bool isFirst: index === 0
                    readonly property bool isLast: index === root.presets.length - 1
                    readonly property bool selected: !root.isRunning
                        ? (root.selectedPresetSec === modelData.sec && root.selectedPresetLabel === modelData.label)
                        : (ShellState.focusTimerTotalSec === modelData.sec && ShellState.focusTimerLabel === modelData.label)

                    Layout.fillWidth: true
                    height: 26

                    radius: ShellState.materialEnabled ? 0 : 9
                    topLeftRadius: ShellState.materialEnabled ? (isFirst ? 13 : 5) : 9
                    bottomLeftRadius: ShellState.materialEnabled ? (isFirst ? 13 : 5) : 9
                    topRightRadius: ShellState.materialEnabled ? (isLast ? 13 : 5) : 9
                    bottomRightRadius: ShellState.materialEnabled ? (isLast ? 13 : 5) : 9

                    color: selected
                        ? (ShellState.materialEnabled
                            ? (modelData.label === "Break" ? Theme.m3SecondaryContainer : Theme.m3PrimaryContainer)
                            : Qt.rgba(root.adaptiveAccent.r, root.adaptiveAccent.g, root.adaptiveAccent.b, root.lightBackdrop ? 0.18 : 0.22))
                        : (presetMouse.containsMouse
                            ? (ShellState.materialEnabled ? Theme.m3SurfaceHighest : root.softHover)
                            : (ShellState.materialEnabled ? Theme.m3SurfaceHigh : root.softSurface))
                    border.color: ShellState.materialEnabled
                        ? "transparent"
                        : (selected ? root.adaptiveAccent : root.softBorder)
                    border.width: ShellState.materialEnabled ? 0 : 1

                    Text {
                        anchors.centerIn: parent
                        text: modelData.text
                        font.family: Theme.fontMono
                        font.pixelSize: 10
                        font.bold: selected
                        color: selected
                            ? (ShellState.materialEnabled
                                ? (modelData.label === "Break" ? Theme.m3OnSecondaryContainer : Theme.m3OnPrimaryContainer)
                                : root.adaptiveAccent)
                            : root.glassTextMuted
                    }

                    MouseArea {
                        id: presetMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            root.selectedPresetSec = modelData.sec;
                            root.selectedPresetLabel = modelData.label;
                            ShellState.startFocusTimer(modelData.sec, modelData.label);
                        }
                    }
                }
            }
        }

        // Action Controls: Play/Pause & Reset
        RowLayout {
            Layout.fillWidth: true
            spacing: 8

            // Primary Start / Pause / Resume Button
            Rectangle {
                Layout.fillWidth: true
                height: 36
                radius: ShellState.materialEnabled ? 18 : 11
                color: ShellState.materialEnabled
                    ? "transparent"
                    : (root.isRunning && !root.isPaused
                        ? Qt.rgba(root.adaptiveAmber.r, root.adaptiveAmber.g, root.adaptiveAmber.b, root.lightBackdrop ? 0.18 : 0.22)
                        : Qt.rgba(root.adaptiveAccent.r, root.adaptiveAccent.g, root.adaptiveAccent.b, root.lightBackdrop ? 0.18 : 0.24))
                border.color: ShellState.materialEnabled
                    ? "transparent"
                    : (root.isRunning && !root.isPaused ? root.adaptiveAmber : root.adaptiveAccent)
                border.width: ShellState.materialEnabled ? 0 : 1

                Rectangle {
                    anchors.fill: parent
                    visible: ShellState.materialEnabled
                    radius: mainBtnMouse.pressed ? 10 : (root.isRunning && !root.isPaused ? 12 : 18)
                    color: root.isRunning && !root.isPaused ? Theme.m3SecondaryContainer : Theme.m3PrimaryContainer
                    Behavior on radius { SpringAnimation { spring: 5.0; damping: 0.48 } }
                }

                RowLayout {
                    anchors.centerIn: parent
                    spacing: 6

                    Icon {
                        name: root.isRunning && !root.isPaused ? "pause" : "play"
                        size: 13
                        color: ShellState.materialEnabled
                            ? (root.isRunning && !root.isPaused ? Theme.m3OnSecondaryContainer : Theme.m3OnPrimaryContainer)
                            : (root.isRunning && !root.isPaused ? root.adaptiveAmber : root.adaptiveAccent)
                    }

                    Text {
                        text: !root.isRunning ? "Start" : (root.isPaused ? "Resume" : "Pause")
                        font.family: Theme.fontFamily
                        font.pixelSize: 12
                        font.bold: true
                        color: ShellState.materialEnabled
                            ? (root.isRunning && !root.isPaused ? Theme.m3OnSecondaryContainer : Theme.m3OnPrimaryContainer)
                            : (root.isRunning && !root.isPaused ? root.adaptiveAmber : root.adaptiveAccent)
                    }
                }

                MouseArea {
                    id: mainBtnMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        if (!root.isRunning) {
                            ShellState.startFocusTimer(root.selectedPresetSec, root.selectedPresetLabel);
                        } else {
                            ShellState.toggleFocusTimerPause();
                        }
                    }
                }
            }

            // Reset / Stop Button
            Item {
                width: 36
                height: 36

                MaterialShape {
                    anchors.fill: parent
                    visible: ShellState.materialEnabled
                    shapeType: resetMouse.pressed ? "squircle" : (resetMouse.containsMouse ? "cookie8" : "squircle")
                    fillColor: resetMouse.containsMouse ? Theme.m3SurfaceHighest : Theme.m3SurfaceHigh
                    scale: resetMouse.pressed ? 0.88 : 1.0
                    Behavior on scale { SpringAnimation { spring: 5.5; damping: 0.45 } }
                }

                Rectangle {
                    anchors.fill: parent
                    radius: 11
                    visible: !ShellState.materialEnabled
                    color: resetMouse.containsMouse ? root.softHover : root.softSurface
                    border.color: root.softBorder
                    border.width: 1
                }

                Icon {
                    anchors.centerIn: parent
                    name: "refresh-cw"
                    size: 13
                    color: root.isRunning ? root.glassTextPrimary : root.glassTextMuted
                }

                MouseArea {
                    id: resetMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: ShellState.stopFocusTimer()
                }
            }
        }
    }
}
