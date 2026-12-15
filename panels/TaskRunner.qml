import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import Quickshell
import Quickshell.Wayland
import "../theme"
import "../services"
import "../components"

PanelWindow {
    id: runnerWindow

    visible: ShellState.runnerOpen
    color: "transparent"

    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }

    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.namespace: "quickshell:runner"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: ShellState.runnerOpen ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

    property string activeCategory: "all"
    property int selectedIndex: 0
    property bool showCreateModal: false
    property string newName: ""
    property string newCommand: ""
    property string newCategory: "System"
    property bool newInteractive: false
    property string toastText: ""

    readonly property var combinedTasks: {
        const wfs = WorkflowService.workflows || [];
        const wfItems = [];
        for (let i = 0; i < wfs.length; i++) {
            const wf = wfs[i];
            if (!wf) continue;
            const steps = wf.steps || [];
            let activeCount = 0;
            const names = [];
            for (let s = 0; s < steps.length; s++) {
                if (steps[s].enabled !== false) {
                    activeCount++;
                    if (names.length < 3) names.push((steps[s].type || "step").toUpperCase() + ": " + (steps[s].value || ""));
                }
            }
            wfItems.push({
                id: "wf:" + (wf.id || i),
                workflowIndex: i,
                isWorkflow: true,
                name: wf.name || ("Workflow " + (i + 1)),
                category: "Workflows",
                command: `${activeCount}/${steps.length} steps • ${names.join(" → ")}`,
                description: wf.subtitle || "Custom Workflow",
                interactive: false
            });
        }
        return wfItems.concat(TaskRunnerService.tasks || []);
    }

    readonly property var categories: {
        const list = combinedTasks;
        const cats = ["all"];
        for (let i = 0; i < list.length; i++) {
            const c = list[i].category || "General";
            if (!cats.includes(c)) cats.push(c);
        }
        return cats;
    }

    readonly property var filteredTasks: {
        const q = searchInput.text.toLowerCase().trim();
        const list = combinedTasks;
        return list.filter(t => {
            if (activeCategory !== "all" && (t.category || "General") !== activeCategory) return false;
            if (q.length > 0) {
                const name = (t.name || "").toLowerCase();
                const cmd = (t.command || "").toLowerCase();
                const cat = (t.category || "").toLowerCase();
                return name.includes(q) || cmd.includes(q) || cat.includes(q);
            }
            return true;
        });
    }

    readonly property var selectedTask: {
        if (filteredTasks.length > 0 && selectedIndex >= 0 && selectedIndex < filteredTasks.length) {
            return filteredTasks[selectedIndex];
        }
        return null;
    }

    onVisibleChanged: {
        if (visible) {
            searchInput.text = "";
            activeCategory = "all";
            selectedIndex = 0;
            showCreateModal = false;
            TaskRunnerService.refresh();
            Qt.callLater(() => searchInput.forceActiveFocus());
        }
    }

    function showToast(msg) {
        toastText = msg;
        toastTimer.restart();
    }

    Timer {
        id: toastTimer
        interval: 2600
        repeat: false
        onTriggered: runnerWindow.toastText = ""
    }

    function moveSelection(delta) {
        const len = filteredTasks.length;
        if (len <= 0) return;
        selectedIndex = Math.max(0, Math.min(len - 1, selectedIndex + delta));
    }

    function runSelected() {
        if (selectedTask && selectedTask.id) {
            if (selectedTask.isWorkflow) {
                WorkflowService.runWorkflow(selectedTask.workflowIndex);
                showToast(`Running workflow '${selectedTask.name}'...`);
            } else {
                TaskRunnerService.runTask(selectedTask.id);
                showToast(`Running '${selectedTask.name}'...`);
            }
        }
    }

    // Backdrop dimmer
    MouseArea {
        anchors.fill: parent
        onClicked: ShellState.runnerOpen = false
        Rectangle {
            anchors.fill: parent
            color: "#000000"
            opacity: runnerWindow.visible ? 0.62 : 0.0
            Behavior on opacity { NumberAnimation { duration: 160 } }
        }
    }

    Item {
        id: stageRoot
        anchors.fill: parent

        ColumnLayout {
            anchors.centerIn: parent
            width: Math.min(parent.width - 80, 1060)
            spacing: 18

            // ── Top Floating Pill Bar ───────────────────────────────────────
            Rectangle {
                Layout.alignment: Qt.AlignHCenter
                height: 44
                radius: 22
                implicitWidth: Math.min(parent.width, topBarRow.implicitWidth + 24)
                color: ShellState.glassEnabled ? Qt.rgba(Theme.bgBase.r, Theme.bgBase.g, Theme.bgBase.b, 0.68) : Theme.bgModal
                border.color: Qt.rgba(1, 1, 1, 0.16)
                border.width: 1

                LiquidGlassSurface {
                    radius: 22
                    visible: ShellState.glassEnabled
                    accentColor: Theme.accentEmerald
                    showShadow: true
                }

                RowLayout {
                    id: topBarRow
                    anchors.centerIn: parent
                    spacing: 8

                    Text {
                        text: "⚡"
                        font.pixelSize: 14
                        Layout.leftMargin: 4
                    }

                    // Category Pills
                    Repeater {
                        model: runnerWindow.categories
                        delegate: Rectangle {
                            required property string modelData
                            readonly property bool active: runnerWindow.activeCategory === modelData
                            height: 28
                            radius: 14
                            implicitWidth: catLbl.implicitWidth + 16
                            color: active ? Qt.rgba(1, 1, 1, 0.16) : (catHover.containsMouse ? Qt.rgba(1, 1, 1, 0.08) : "transparent")
                            border.color: active ? Qt.rgba(1, 1, 1, 0.75) : "transparent"
                            border.width: active ? 1.5 : 0

                            Text {
                                id: catLbl
                                anchors.centerIn: parent
                                text: modelData === "all" ? "All" : modelData
                                font.family: Theme.fontFamily
                                font.pixelSize: 11
                                font.bold: active
                                color: active ? Theme.textPrimary : Theme.textSecondary
                            }
                            MouseArea {
                                id: catHover
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    runnerWindow.activeCategory = modelData;
                                    runnerWindow.selectedIndex = 0;
                                }
                            }
                        }
                    }

                    Rectangle { width: 1; height: 18; color: Qt.rgba(1, 1, 1, 0.16) }

                    // Search
                    Rectangle {
                        width: 200
                        height: 28
                        radius: 14
                        color: Qt.rgba(0, 0, 0, 0.35)
                        border.color: searchInput.activeFocus ? Theme.accentEmerald : Qt.rgba(1, 1, 1, 0.12)
                        border.width: 1
                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: 10
                            anchors.rightMargin: 10
                            spacing: 6
                            Text { text: "󰍉"; font.family: Theme.fontMono; font.pixelSize: 12; color: Theme.textMuted }
                            TextInput {
                                id: searchInput
                                Layout.fillWidth: true
                                color: Theme.textPrimary
                                font.family: Theme.fontFamily
                                font.pixelSize: 12
                                clip: true
                                onTextChanged: runnerWindow.selectedIndex = 0
                                Keys.onDownPressed: runnerWindow.moveSelection(1)
                                Keys.onUpPressed: runnerWindow.moveSelection(-1)
                                Keys.onReturnPressed: runnerWindow.runSelected()
                                Keys.onEscapePressed: {
                                    if (runnerWindow.showCreateModal) runnerWindow.showCreateModal = false;
                                    else if (text !== "") text = "";
                                    else ShellState.runnerOpen = false;
                                }
                                Text {
                                    anchors.fill: parent
                                    text: "Search tasks..."
                                    color: Theme.textMuted
                                    font: parent.font
                                    visible: parent.text === ""
                                }
                            }
                        }
                    }

                    // + New Task Toggle
                    Rectangle {
                        height: 28
                        radius: 14
                        implicitWidth: newTxt.implicitWidth + 16
                        color: runnerWindow.showCreateModal ? Theme.accentEmerald : Qt.rgba(Theme.accentEmerald.r, Theme.accentEmerald.g, Theme.accentEmerald.b, 0.18)
                        border.color: Theme.accentEmerald
                        border.width: 1
                        Text {
                            id: newTxt
                            anchors.centerIn: parent
                            text: runnerWindow.showCreateModal ? "Back" : "+ New"
                            font.family: Theme.fontMono
                            font.pixelSize: 10
                            font.bold: true
                            color: runnerWindow.showCreateModal ? "#071018" : Theme.accentEmerald
                        }
                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: runnerWindow.showCreateModal = !runnerWindow.showCreateModal
                        }
                    }

                    // Close X
                    Rectangle {
                        width: 26
                        height: 26
                        radius: 13
                        color: closeHover.containsMouse ? Qt.rgba(1, 0.35, 0.35, 0.28) : "transparent"
                        Text { anchors.centerIn: parent; text: "✕"; font.pixelSize: 11; color: Theme.textSecondary }
                        MouseArea {
                            id: closeHover
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: ShellState.runnerOpen = false
                        }
                    }
                }
            }

            // ── Main Split: Left Vertical Curved-Arc + Right Task & Output ──
            RowLayout {
                Layout.fillWidth: true
                Layout.preferredHeight: 540
                spacing: 24

                // ── LEFT: Vertical Curved-Arc Carousel ──────────────────────
                Item {
                    id: arcViewport
                    Layout.preferredWidth: 420
                    Layout.fillHeight: true
                    clip: true

                    MouseArea {
                        anchors.fill: parent
                        acceptedButtons: Qt.NoButton
                        onWheel: wheel => {
                            if (wheel.angleDelta.y < 0) runnerWindow.moveSelection(1);
                            else if (wheel.angleDelta.y > 0) runnerWindow.moveSelection(-1);
                        }
                    }

                    Text {
                        anchors.centerIn: parent
                        visible: runnerWindow.filteredTasks.length === 0
                        text: TaskRunnerService.loading ? "Loading tasks..." : "No tasks found"
                        font.family: Theme.fontFamily
                        font.pixelSize: 14
                        color: Theme.textMuted
                    }

                    Repeater {
                        model: runnerWindow.filteredTasks
                        delegate: Item {
                            id: arcItem
                            required property var modelData
                            required property int index

                            readonly property int diff: index - runnerWindow.selectedIndex
                            readonly property int absDiff: Math.abs(diff)
                            readonly property bool isSelected: diff === 0
                            readonly property bool isRunning: TaskRunnerService.runningTaskId === modelData.id

                            readonly property real angleRad: Math.max(-1.25, Math.min(1.25, diff * 0.28))
                            readonly property real arcRadius: 210
                            readonly property real cardW: isSelected ? 336 : 302
                            readonly property real cardH: isSelected ? 76 : 62
                            readonly property real centerY: (arcViewport.height - cardH) / 2

                            visible: absDiff <= 4

                            width: cardW
                            height: cardH
                            x: 10 + (Math.cos(angleRad) * arcRadius - (arcRadius - 54))
                            y: centerY + (diff * 73 - (diff === 0 ? 0 : (diff > 0 ? 1 : -1) * (absDiff * (absDiff - 1) * 3.5)))
                            z: 30 - absDiff

                            scale: isSelected ? 1.0 : Math.max(0.76, 1.0 - absDiff * 0.065)
                            opacity: isSelected ? 1.0 : Math.max(0.14, 0.92 - absDiff * 0.19)

                            Behavior on x { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
                            Behavior on y { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
                            Behavior on scale { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
                            Behavior on opacity { NumberAnimation { duration: 180 } }

                            Rectangle {
                                anchors.centerIn: parent
                                width: parent.width + 10
                                height: parent.height + 10
                                radius: 22
                                visible: isSelected
                                color: Theme.accentEmerald
                                opacity: 0.16
                            }

                            Rectangle {
                                anchors.fill: parent
                                radius: isSelected ? 18 : 14
                                color: isSelected
                                    ? Qt.rgba(Theme.bgBase.r, Theme.bgBase.g, Theme.bgBase.b, 0.84)
                                    : Qt.rgba(Theme.bgBase.r, Theme.bgBase.g, Theme.bgBase.b, 0.62)
                                border.color: isSelected
                                    ? "#ffffff"
                                    : (itemHover.containsMouse ? Qt.rgba(1, 1, 1, 0.36) : Qt.rgba(1, 1, 1, 0.14))
                                border.width: isSelected ? 1.8 : 1
                                clip: true

                                RowLayout {
                                    anchors.fill: parent
                                    anchors.leftMargin: 14
                                    anchors.rightMargin: 14
                                    spacing: 10

                                    Rectangle {
                                        width: isSelected ? 40 : 34
                                        height: isSelected ? 40 : 34
                                        radius: 10
                                        color: Qt.rgba(Theme.accentEmerald.r, Theme.accentEmerald.g, Theme.accentEmerald.b, 0.18)
                                        border.color: Qt.rgba(Theme.accentEmerald.r, Theme.accentEmerald.g, Theme.accentEmerald.b, 0.45)
                                        border.width: 1
                                        Icon {
                                            anchors.centerIn: parent
                                            name: arcItem.isRunning ? "refresh-cw" : "play"
                                            size: 15
                                            color: Theme.accentEmerald
                                        }
                                    }

                                    ColumnLayout {
                                        Layout.fillWidth: true
                                        spacing: 2
                                        Text {
                                            Layout.fillWidth: true
                                            text: modelData.name || "Task"
                                            font.family: Theme.fontFamily
                                            font.pixelSize: isSelected ? 13 : 12
                                            font.bold: isSelected
                                            color: isSelected ? "#ffffff" : Theme.textPrimary
                                            elide: Text.ElideRight
                                        }
                                        Text {
                                            Layout.fillWidth: true
                                            text: `${modelData.category || "General"} • ${modelData.command || ""}`
                                            font.family: Theme.fontMono
                                            font.pixelSize: 10
                                            color: isSelected ? Theme.accentEmerald : Theme.textMuted
                                            elide: Text.ElideRight
                                        }
                                    }

                                    Rectangle {
                                        visible: isSelected
                                        height: 24
                                        radius: 12
                                        implicitWidth: runPillTxt.implicitWidth + 14
                                        color: Qt.rgba(Theme.accentEmerald.r, Theme.accentEmerald.g, Theme.accentEmerald.b, 0.24)
                                        border.color: Theme.accentEmerald
                                        border.width: 1
                                        Text {
                                            id: runPillTxt
                                            anchors.centerIn: parent
                                            text: arcItem.isRunning ? "..." : "↵ Run"
                                            font.family: Theme.fontMono
                                            font.pixelSize: 10
                                            font.bold: true
                                            color: "#ffffff"
                                        }
                                    }
                                }

                                MouseArea {
                                    id: itemHover
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        runnerWindow.showCreateModal = false;
                                        if (isSelected) runnerWindow.runSelected();
                                        else runnerWindow.selectedIndex = index;
                                    }
                                }
                            }
                        }
                    }
                }

                // ── RIGHT: Liquid Glass Task Inspector & Output / Create ────
                Rectangle {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    radius: 22
                    color: ShellState.glassEnabled ? Qt.rgba(Theme.bgBase.r, Theme.bgBase.g, Theme.bgBase.b, 0.62) : Theme.bgModal
                    border.color: Qt.rgba(1, 1, 1, 0.16)
                    border.width: 1
                    clip: true

                    LiquidGlassSurface {
                        radius: 22
                        visible: ShellState.glassEnabled
                        accentColor: Theme.accentEmerald
                        showShadow: true
                    }

                    // Mode A: Create New Task Form
                    ColumnLayout {
                        anchors.fill: parent
                        anchors.margins: 22
                        spacing: 14
                        visible: runnerWindow.showCreateModal

                        Text {
                            text: "CREATE NEW TASK"
                            font.family: Theme.fontMono
                            font.pixelSize: 12
                            font.bold: true
                            color: Theme.accentEmerald
                        }

                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 6
                            Text { text: "Task Name"; font.family: Theme.fontFamily; font.pixelSize: 11; color: Theme.textSecondary }
                            Rectangle {
                                Layout.fillWidth: true
                                height: 36
                                radius: 10
                                color: Qt.rgba(0, 0, 0, 0.38)
                                border.color: Theme.borderDim
                                border.width: 1
                                TextInput {
                                    anchors.fill: parent
                                    anchors.margins: 10
                                    color: Theme.textPrimary
                                    font.family: Theme.fontFamily
                                    font.pixelSize: 12
                                    text: runnerWindow.newName
                                    onTextChanged: runnerWindow.newName = text
                                }
                            }
                        }

                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 6
                            Text { text: "Shell Command"; font.family: Theme.fontFamily; font.pixelSize: 11; color: Theme.textSecondary }
                            Rectangle {
                                Layout.fillWidth: true
                                height: 36
                                radius: 10
                                color: Qt.rgba(0, 0, 0, 0.38)
                                border.color: Theme.borderDim
                                border.width: 1
                                TextInput {
                                    anchors.fill: parent
                                    anchors.margins: 10
                                    color: Theme.textPrimary
                                    font.family: Theme.fontMono
                                    font.pixelSize: 12
                                    text: runnerWindow.newCommand
                                    onTextChanged: runnerWindow.newCommand = text
                                }
                            }
                        }

                        RowLayout {
                            spacing: 8
                            Text { text: "Category:"; font.family: Theme.fontFamily; font.pixelSize: 11; color: Theme.textSecondary }
                            Repeater {
                                model: ["System", "Dev", "Network", "Media"]
                                delegate: Rectangle {
                                    required property string modelData
                                    readonly property bool active: runnerWindow.newCategory === modelData
                                    height: 26
                                    radius: 13
                                    implicitWidth: ncLbl.implicitWidth + 14
                                    color: active ? Theme.accentEmerald : Qt.rgba(255, 255, 255, 0.06)
                                    Text {
                                        id: ncLbl
                                        anchors.centerIn: parent
                                        text: modelData
                                        font.family: Theme.fontMono
                                        font.pixelSize: 10
                                        font.bold: active
                                        color: active ? "#071018" : Theme.textSecondary
                                    }
                                    MouseArea {
                                        anchors.fill: parent
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: runnerWindow.newCategory = modelData
                                    }
                                }
                            }
                        }

                        RowLayout {
                            spacing: 8
                            Rectangle {
                                width: 18; height: 18; radius: 5
                                color: runnerWindow.newInteractive ? Theme.accentEmerald : "transparent"
                                border.color: Theme.accentEmerald; border.width: 1
                                Text { anchors.centerIn: parent; text: runnerWindow.newInteractive ? "✓" : ""; font.pixelSize: 11; color: "#071018" }
                                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: runnerWindow.newInteractive = !runnerWindow.newInteractive }
                            }
                            Text { text: "Run interactively in Kitty terminal"; font.family: Theme.fontFamily; font.pixelSize: 11; color: Theme.textSecondary }
                        }

                        Item { Layout.fillHeight: true }

                        RowLayout {
                            Layout.fillWidth: true
                            Item { Layout.fillWidth: true }
                            Rectangle {
                                height: 34
                                radius: 17
                                implicitWidth: saveBtnTxt.implicitWidth + 24
                                color: (runnerWindow.newName.trim() && runnerWindow.newCommand.trim()) ? Theme.accentEmerald : Qt.rgba(255, 255, 255, 0.08)
                                Text {
                                    id: saveBtnTxt
                                    anchors.centerIn: parent
                                    text: "Save & Add Task"
                                    font.family: Theme.fontFamily
                                    font.pixelSize: 12
                                    font.bold: true
                                    color: (runnerWindow.newName.trim() && runnerWindow.newCommand.trim()) ? "#071018" : Theme.textMuted
                                }
                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    enabled: Boolean(runnerWindow.newName.trim() && runnerWindow.newCommand.trim())
                                    onClicked: {
                                        TaskRunnerService.createTask(runnerWindow.newName.trim(), runnerWindow.newCommand.trim(), runnerWindow.newInteractive, runnerWindow.newCategory);
                                        runnerWindow.showToast(`Saved '${runnerWindow.newName.trim()}'`);
                                        runnerWindow.newName = "";
                                        runnerWindow.newCommand = "";
                                        runnerWindow.showCreateModal = false;
                                    }
                                }
                            }
                        }
                    }

                    // Mode B: Selected Task Inspector + Live Output
                    ColumnLayout {
                        anchors.fill: parent
                        anchors.margins: 20
                        spacing: 12
                        visible: !runnerWindow.showCreateModal && runnerWindow.selectedTask !== null

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 10
                            ColumnLayout {
                                Layout.fillWidth: true
                                spacing: 2
                                Text {
                                    Layout.fillWidth: true
                                    text: runnerWindow.selectedTask ? runnerWindow.selectedTask.name : ""
                                    font.family: Theme.fontFamily
                                    font.pixelSize: 17
                                    font.bold: true
                                    color: Theme.textPrimary
                                    elide: Text.ElideRight
                                }
                                Text {
                                    text: runnerWindow.selectedTask ? `${runnerWindow.selectedTask.category || "General"} • ${runnerWindow.selectedTask.interactive ? "Interactive Terminal" : "Background"}` : ""
                                    font.family: Theme.fontMono
                                    font.pixelSize: 10
                                    color: Theme.accentEmerald
                                }
                            }

                            Rectangle {
                                height: 30
                                radius: 15
                                implicitWidth: delTaskTxt.implicitWidth + 16
                                color: delTaskHover.containsMouse ? Qt.rgba(Theme.accentRose.r, Theme.accentRose.g, Theme.accentRose.b, 0.25) : Qt.rgba(255, 255, 255, 0.06)
                                border.color: delTaskHover.containsMouse ? Theme.accentRose : Theme.borderDim
                                border.width: 1
                                Text { id: delTaskTxt; anchors.centerIn: parent; text: "Delete"; font.family: Theme.fontFamily; font.pixelSize: 11; color: Theme.accentRose }
                                MouseArea {
                                    id: delTaskHover
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        if (runnerWindow.selectedTask) {
                                            TaskRunnerService.deleteTask(runnerWindow.selectedTask.id);
                                            runnerWindow.selectedIndex = 0;
                                        }
                                    }
                                }
                            }

                            Rectangle {
                                height: 30
                                radius: 15
                                implicitWidth: runTaskTxt.implicitWidth + 22
                                color: Theme.accentEmerald
                                Text { id: runTaskTxt; anchors.centerIn: parent; text: "↵ Run Task"; font.family: Theme.fontFamily; font.pixelSize: 11; font.bold: true; color: "#071018" }
                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: runnerWindow.runSelected()
                                }
                            }
                        }

                        // Command Preview Box
                        Rectangle {
                            Layout.fillWidth: true
                            implicitHeight: cmdPreviewTxt.implicitHeight + 20
                            radius: 12
                            color: Qt.rgba(0, 0, 0, 0.40)
                            border.color: Theme.borderDim
                            border.width: 1
                            TextEdit {
                                id: cmdPreviewTxt
                                anchors.fill: parent
                                anchors.margins: 10
                                text: runnerWindow.selectedTask ? (runnerWindow.selectedTask.command || "") : ""
                                font.family: Theme.fontMono
                                font.pixelSize: 12
                                color: Theme.accentCyan
                                wrapMode: TextEdit.Wrap
                                readOnly: true
                                selectByMouse: true
                            }
                        }

                        Text {
                            text: "EXECUTION OUTPUT"
                            font.family: Theme.fontMono
                            font.pixelSize: 10
                            font.bold: true
                            color: Theme.textMuted
                        }

                        Rectangle {
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            radius: 12
                            color: Qt.rgba(0, 0, 0, 0.42)
                            border.color: Theme.borderDim
                            border.width: 1
                            clip: true

                            Flickable {
                                id: outFlick
                                anchors.fill: parent
                                anchors.margins: 10
                                contentWidth: width
                                contentHeight: outEdit.implicitHeight
                                clip: true
                                boundsBehavior: Flickable.StopAtBounds

                                ScrollBar.vertical: ScrollBar {
                                    active: true
                                    policy: outFlick.contentHeight > outFlick.height ? ScrollBar.AlwaysOn : ScrollBar.AsNeeded
                                }

                                TextEdit {
                                    id: outEdit
                                    width: outFlick.width - 8
                                    text: TaskRunnerService.runningTaskId !== ""
                                        ? "Executing task..."
                                        : (TaskRunnerService.lastExecutedResult || "Press Enter or click 'Run Task' to execute.")
                                    font.family: Theme.fontMono
                                    font.pixelSize: 11
                                    color: Theme.textSecondary
                                    wrapMode: TextEdit.Wrap
                                    readOnly: true
                                    selectByMouse: true
                                }
                            }
                        }

                        RowLayout {
                            Layout.fillWidth: true
                            Text {
                                text: runnerWindow.toastText
                                font.family: Theme.fontMono
                                font.pixelSize: 10
                                color: Theme.accentEmerald
                            }
                            Item { Layout.fillWidth: true }
                            Text {
                                text: "↑↓ / Wheel Scroll Arc  •  ↵ Run  •  Esc Close"
                                font.family: Theme.fontMono
                                font.pixelSize: 10
                                color: Theme.textMuted
                            }
                        }
                    }
                }
            }
        }
    }
}
