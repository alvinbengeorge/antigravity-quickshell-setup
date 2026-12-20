import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import Quickshell
import Quickshell.Wayland
import Quickshell.Io
import "../theme"
import "../services"
import "../components"

PanelWindow {
    id: quakeWin

    visible: ShellState.quakeOpen
    color: "transparent"

    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }

    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.namespace: "quickshell:quake"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: ShellState.quakeOpen ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

    property string cwd: Quickshell.env("HOME") || "/"
    property string outputText: ""
    property string errorText: ""
    property string lastCmd: ""
    property int lastExitCode: 0
    property int lastDurationMs: 0
    property bool hasRun: false
    property real runStartMs: 0
    property var history: []
    property int historyIndex: -1
    property string draftCmd: ""
    property bool copiedFlash: false

    readonly property var quickChips: ["git status", "free -h", "df -h", "uptime", "ip -br a"]

    function shortCwd() {
        const home = Quickshell.env("HOME") || "";
        if (home.length > 0 && cwd.startsWith(home)) {
            return "~" + cwd.slice(home.length);
        }
        return cwd;
    }

    readonly property string cwdMarker: "__QS_CWD_MARKER__"

    function runCommand(rawCmd) {
        const cmd = String(rawCmd || "").trim();
        if (cmd.length === 0) return;

        // Add to history (dedupe consecutive)
        if (history.length === 0 || history[history.length - 1] !== cmd) {
            const h = history.slice();
            h.push(cmd);
            if (h.length > 50) h.shift();
            history = h;
        }
        historyIndex = -1;
        draftCmd = "";
        lastCmd = cmd;
        hasRun = true;

        if (cmd === "clear") {
            outputText = "";
            errorText = "";
            hasRun = false;
            cmdInput.text = "";
            return;
        }

        if (cmdProc.running) cmdProc.running = false;
        outputText = "";
        errorText = "";
        runStartMs = Date.now();
        // Run command inside cwd and emit final cwd on a sentinel line so even chained `cd && ...` works cleanly
        const wrapped = "cd " + JSON.stringify(cwd) + " && { " + cmd + "; }; __qs_rc=$?; printf '\\n" + cwdMarker + "%s' \"$PWD\"; exit $__qs_rc";
        cmdProc.command = ["bash", "-lc", wrapped];
        cmdProc.running = true;
        cmdInput.text = "";
    }

    function copyOutput() {
        const full = (outputText + (errorText.length > 0 ? ("\n" + errorText) : "")).trim();
        if (full.length === 0) return;
        Quickshell.execDetached(["wl-copy", full]);
        copiedFlash = true;
        copyTimer.restart();
    }

    Timer {
        id: copyTimer
        interval: 1200
        onTriggered: quakeWin.copiedFlash = false
    }

    Process {
        id: cmdProc
        stdout: StdioCollector {
            onStreamFinished: {
                const marker = "\n" + quakeWin.cwdMarker;
                const idx = text.lastIndexOf(marker);
                if (idx >= 0) {
                    const body = text.slice(0, idx);
                    const nextDir = text.slice(idx + marker.length).trim();
                    if (nextDir.length > 0 && nextDir.indexOf("\n") === -1 && nextDir.startsWith("/")) {
                        quakeWin.cwd = nextDir;
                    }
                    quakeWin.outputText = body;
                } else {
                    quakeWin.outputText = text;
                }
            }
        }
        stderr: StdioCollector {
            onStreamFinished: {
                quakeWin.errorText = text;
            }
        }
        onExited: (exitCode, exitStatus) => {
            quakeWin.lastExitCode = exitCode;
            quakeWin.lastDurationMs = Math.max(1, Date.now() - quakeWin.runStartMs);
        }
    }

    onVisibleChanged: {
        if (visible) {
            Qt.callLater(() => cmdInput.forceActiveFocus());
        }
    }

    // Click outside to dismiss
    MouseArea {
        anchors.fill: parent
        onClicked: ShellState.quakeOpen = false
    }

    // Top-anchored drop-down drawer
    Rectangle {
        id: drawerCard
        anchors.horizontalCenter: parent.horizontalCenter
        y: ShellState.quakeOpen ? 56 : -height
        width: Math.min(820, parent.width - 48)
        height: Math.min(460, Math.max(150, mainCol.implicitHeight + 28))
        radius: ShellState.materialEnabled ? 26 : 16
        color: ShellState.glassEnabled
            ? (ShellState.materialEnabled ? "transparent" : (ShellState.appleGlassEnabled ? "transparent" : Qt.rgba(Theme.bgModal.r, Theme.bgModal.g, Theme.bgModal.b, 0.56)))
            : Theme.bgModal
        border.color: ShellState.glassEnabled ? "transparent" : Theme.borderGlow
        border.width: ShellState.glassEnabled ? 0 : 1

        Behavior on y { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
        Behavior on height { NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }

        LiquidGlassSurface {
            id: drawerGlass
            radius: drawerCard.radius
            visible: ShellState.glassEnabled && ShellState.quakeOpen
            popupSurface: true
            textProtection: true
            accentColor: cmdProc.running ? Theme.accentAmber : Theme.accentCyan
            showShadow: true
        }

        // Absorb clicks inside drawer
        MouseArea {
            anchors.fill: parent
        }

        ColumnLayout {
            id: mainCol
            anchors.fill: parent
            anchors.margins: 14
            spacing: 10

            // Header bar: badge + cwd + quick actions
            RowLayout {
                Layout.fillWidth: true
                spacing: 8

                Item {
                    width: 24
                    height: 24

                    MaterialShape {
                        anchors.fill: parent
                        visible: ShellState.materialEnabled
                        shapeType: cmdProc.running ? "cookie12" : "cookie8"
                        fillColor: cmdProc.running ? Theme.m3SecondaryContainer : Theme.m3PrimaryContainer
                        RotationAnimator on rotationDeg {
                            from: 0; to: 360
                            duration: 8000
                            loops: Animation.Infinite
                            running: ShellState.materialEnabled && cmdProc.running
                        }
                    }

                    Rectangle {
                        anchors.fill: parent
                        radius: 7
                        visible: !ShellState.materialEnabled
                        color: Qt.rgba(Theme.accentCyan.r, Theme.accentCyan.g, Theme.accentCyan.b, 0.16)
                        border.color: Qt.rgba(Theme.accentCyan.r, Theme.accentCyan.g, Theme.accentCyan.b, 0.35)
                        border.width: 1
                    }

                    Icon {
                        anchors.centerIn: parent
                        name: "terminal"
                        size: 13
                        color: ShellState.materialEnabled
                            ? (cmdProc.running ? Theme.m3OnSecondaryContainer : Theme.m3OnPrimaryContainer)
                            : Theme.accentCyan
                    }
                }

                Text {
                    text: "QUICK SHELL"
                    font.family: Theme.fontMono
                    font.pixelSize: 10
                    font.bold: true
                    color: drawerGlass.adaptiveTextMuted
                }

                Rectangle {
                    height: 20
                    implicitWidth: Math.min(260, cwdTxt.implicitWidth + 14)
                    radius: 10
                    clip: true
                    color: ShellState.materialEnabled ? Theme.m3SurfaceHighest : Qt.rgba(1, 1, 1, 0.08)
                    Text {
                        id: cwdTxt
                        anchors.centerIn: parent
                        width: parent.width - 12
                        text: quakeWin.shortCwd().replace(/\s+/g, " ")
                        font.family: Theme.fontMono
                        font.pixelSize: 10
                        color: drawerGlass.adaptiveTextSecondary
                        maximumLineCount: 1
                        elide: Text.ElideMiddle
                        horizontalAlignment: Text.AlignHCenter
                    }
                }

                Item { Layout.fillWidth: true }

                // Status pill after run
                Rectangle {
                    visible: quakeWin.hasRun
                    height: 20
                    implicitWidth: statusTxt.implicitWidth + 12
                    radius: 10
                    color: cmdProc.running
                        ? Qt.rgba(Theme.accentAmber.r, Theme.accentAmber.g, Theme.accentAmber.b, 0.20)
                        : (quakeWin.lastExitCode === 0
                            ? Qt.rgba(Theme.accentEmerald.r, Theme.accentEmerald.g, Theme.accentEmerald.b, 0.20)
                            : Qt.rgba(Theme.accentRose.r, Theme.accentRose.g, Theme.accentRose.b, 0.20))

                    Text {
                        id: statusTxt
                        anchors.centerIn: parent
                        text: cmdProc.running
                            ? "RUNNING..."
                            : `exit ${quakeWin.lastExitCode} • ${quakeWin.lastDurationMs}ms`
                        font.family: Theme.fontMono
                        font.pixelSize: 9
                        font.bold: true
                        color: cmdProc.running
                            ? Theme.accentAmber
                            : (quakeWin.lastExitCode === 0 ? Theme.accentEmerald : Theme.accentRose)
                    }
                }

                // Copy Output button
                Rectangle {
                    visible: quakeWin.outputText.length > 0 || quakeWin.errorText.length > 0
                    height: 22
                    implicitWidth: copyTxt.implicitWidth + 12
                    radius: 11
                    color: copyMouse.containsMouse ? Qt.rgba(1, 1, 1, 0.14) : Qt.rgba(1, 1, 1, 0.06)
                    Text {
                        id: copyTxt
                        anchors.centerIn: parent
                        text: quakeWin.copiedFlash ? "Copied!" : "Copy"
                        font.family: Theme.fontMono
                        font.pixelSize: 9
                        color: quakeWin.copiedFlash ? Theme.accentEmerald : drawerGlass.adaptiveTextPrimary
                    }
                    MouseArea {
                        id: copyMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: quakeWin.copyOutput()
                    }
                }

                // Clear button
                Rectangle {
                    visible: quakeWin.hasRun
                    height: 22
                    implicitWidth: clrTxt.implicitWidth + 12
                    radius: 11
                    color: clrMouse.containsMouse ? Qt.rgba(1, 1, 1, 0.14) : Qt.rgba(1, 1, 1, 0.06)
                    Text {
                        id: clrTxt
                        anchors.centerIn: parent
                        text: "Clear"
                        font.family: Theme.fontMono
                        font.pixelSize: 9
                        color: drawerGlass.adaptiveTextMuted
                    }
                    MouseArea {
                        id: clrMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            quakeWin.outputText = "";
                            quakeWin.errorText = "";
                            quakeWin.hasRun = false;
                        }
                    }
                }

                Text {
                    text: "ESC"
                    font.family: Theme.fontMono
                    font.pixelSize: 9
                    color: drawerGlass.adaptiveTextMuted
                }
            }

            // Command Input Row
            Rectangle {
                Layout.fillWidth: true
                height: 40
                radius: ShellState.materialEnabled ? 20 : 10
                color: ShellState.materialEnabled ? Theme.m3SurfaceHighest : Qt.rgba(0, 0, 0, ShellState.glassEnabled ? 0.16 : 0.28)
                border.color: ShellState.materialEnabled
                    ? "transparent"
                    : (cmdInput.activeFocus ? Theme.accentCyan : Qt.rgba(1, 1, 1, 0.14))
                border.width: ShellState.materialEnabled ? 0 : 1

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 12
                    anchors.rightMargin: 10
                    spacing: 8

                    Text {
                        text: "$"
                        font.family: Theme.fontMono
                        font.pixelSize: 14
                        font.bold: true
                        color: drawerGlass.adaptiveAccent(Theme.accentCyan)
                    }

                    TextInput {
                        id: cmdInput
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        verticalAlignment: TextInput.AlignVCenter
                        font.family: Theme.fontMono
                        font.pixelSize: 13
                        color: drawerGlass.adaptiveTextPrimary
                        selectionColor: Theme.accentCyan
                        clip: true

                        Keys.onEscapePressed: ShellState.quakeOpen = false
                        Keys.onReturnPressed: quakeWin.runCommand(text)
                        Keys.onEnterPressed: quakeWin.runCommand(text)

                        Keys.onPressed: event => {
                            if ((event.modifiers & Qt.ControlModifier) && event.key === Qt.Key_L) {
                                quakeWin.outputText = "";
                                quakeWin.errorText = "";
                                quakeWin.hasRun = false;
                                event.accepted = true;
                            } else if ((event.modifiers & Qt.ControlModifier) && event.key === Qt.Key_C && cmdProc.running) {
                                cmdProc.running = false;
                                quakeWin.errorText += "\n[Cancelled]";
                                event.accepted = true;
                            } else if (event.key === Qt.Key_Up) {
                                if (quakeWin.history.length > 0) {
                                    if (quakeWin.historyIndex === -1) {
                                        quakeWin.draftCmd = text;
                                        quakeWin.historyIndex = quakeWin.history.length - 1;
                                    } else if (quakeWin.historyIndex > 0) {
                                        quakeWin.historyIndex -= 1;
                                    }
                                    text = quakeWin.history[quakeWin.historyIndex];
                                    cursorPosition = text.length;
                                }
                                event.accepted = true;
                            } else if (event.key === Qt.Key_Down) {
                                if (quakeWin.historyIndex !== -1) {
                                    if (quakeWin.historyIndex < quakeWin.history.length - 1) {
                                        quakeWin.historyIndex += 1;
                                        text = quakeWin.history[quakeWin.historyIndex];
                                    } else {
                                        quakeWin.historyIndex = -1;
                                        text = quakeWin.draftCmd;
                                    }
                                    cursorPosition = text.length;
                                }
                                event.accepted = true;
                            }
                        }

                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            text: "Type a command (cd, git status, curl, python3 -c ...)"
                            font.family: Theme.fontMono
                            font.pixelSize: 12
                            color: drawerGlass.adaptiveTextMuted
                            visible: cmdInput.text.length === 0
                        }
                    }

                    Text {
                        visible: cmdProc.running
                        text: "Ctrl+C stop"
                        font.family: Theme.fontMono
                        font.pixelSize: 9
                        color: Theme.accentAmber
                    }
                }
            }

            // Quick starter chips when idle
            RowLayout {
                visible: !quakeWin.hasRun
                Layout.fillWidth: true
                spacing: 6

                Repeater {
                    model: quakeWin.quickChips
                    delegate: Rectangle {
                        required property string modelData
                        height: 24
                        implicitWidth: chipTxt.implicitWidth + 14
                        radius: 12
                        color: chipMouse.containsMouse
                            ? (ShellState.materialEnabled ? Theme.m3PrimaryContainer : Qt.rgba(Theme.accentCyan.r, Theme.accentCyan.g, Theme.accentCyan.b, 0.20))
                            : (ShellState.materialEnabled ? Theme.m3SurfaceHigh : Qt.rgba(1, 1, 1, 0.06))
                        border.color: ShellState.materialEnabled ? "transparent" : Qt.rgba(1, 1, 1, 0.12)
                        border.width: ShellState.materialEnabled ? 0 : 1

                        Text {
                            id: chipTxt
                            anchors.centerIn: parent
                            text: modelData
                            font.family: Theme.fontMono
                            font.pixelSize: 10
                            color: chipMouse.containsMouse
                                ? (ShellState.materialEnabled ? Theme.m3OnPrimaryContainer : Theme.accentCyan)
                                : drawerGlass.adaptiveTextSecondary
                        }

                        MouseArea {
                            id: chipMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: quakeWin.runCommand(modelData)
                        }
                    }
                }

                Item { Layout.fillWidth: true }
            }

            // Output Transcript Area
            Rectangle {
                visible: quakeWin.hasRun
                Layout.fillWidth: true
                Layout.preferredHeight: Math.min(320, Math.max(70, outCol.implicitHeight + 20))
                radius: ShellState.materialEnabled ? 16 : 10
                color: ShellState.materialEnabled ? Theme.m3SurfaceLowest : Qt.rgba(0, 0, 0, ShellState.glassEnabled ? 0.18 : 0.34)
                clip: true

                Flickable {
                    id: outFlick
                    anchors.fill: parent
                    anchors.margins: 10
                    contentWidth: width
                    contentHeight: outCol.implicitHeight
                    clip: true
                    boundsBehavior: Flickable.StopAtBounds

                    ColumnLayout {
                        id: outCol
                        width: outFlick.width
                        spacing: 6

                        Text {
                            Layout.fillWidth: true
                            text: "$ " + quakeWin.lastCmd
                            font.family: Theme.fontMono
                            font.pixelSize: 11
                            font.bold: true
                            color: drawerGlass.adaptiveAccent(Theme.accentCyan)
                            wrapMode: Text.WrapAnywhere
                        }

                        TextEdit {
                            Layout.fillWidth: true
                            visible: quakeWin.outputText.length > 0
                            readOnly: true
                            selectByMouse: true
                            text: quakeWin.outputText.replace(/\n$/, "")
                            font.family: Theme.fontMono
                            font.pixelSize: 11
                            color: drawerGlass.adaptiveTextPrimary
                            wrapMode: TextEdit.WrapAnywhere
                        }

                        TextEdit {
                            Layout.fillWidth: true
                            visible: quakeWin.errorText.length > 0
                            readOnly: true
                            selectByMouse: true
                            text: quakeWin.errorText.replace(/\n$/, "")
                            font.family: Theme.fontMono
                            font.pixelSize: 11
                            color: Theme.accentRose
                            wrapMode: TextEdit.WrapAnywhere
                        }

                        Text {
                            visible: !cmdProc.running && quakeWin.outputText.length === 0 && quakeWin.errorText.length === 0
                            text: "(no output)"
                            font.family: Theme.fontMono
                            font.pixelSize: 10
                            color: drawerGlass.adaptiveTextMuted
                        }
                    }
                }
            }
        }
    }
}
