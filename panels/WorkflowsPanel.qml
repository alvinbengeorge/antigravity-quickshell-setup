import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import Quickshell
import Quickshell.Wayland
import "../theme"
import "../services"
import "../components"

PanelWindow {
    id: wfWindow

    visible: ShellState.workflowsOpen
    color: "transparent"

    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }

    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.namespace: "quickshell:workflows"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: ShellState.workflowsOpen ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None

    property int selectedIndex: 0
    property int draggingStepIndex: -1
    property int focusedStepIndex: -1
    property string focusedStepType: ""
    property string focusedStepQuery: ""

    readonly property var stepSuggestions: {
        if (focusedStepIndex < 0) return [];
        const q = (focusedStepQuery || "").toLowerCase().trim();
        if (focusedStepType === "ipc") {
            const source = WorkflowService.ipcPresets;
            if (!q) return source.slice(0, 10);
            return source.filter(item =>
                item.cmd.toLowerCase().includes(q) || item.desc.toLowerCase().includes(q)
            ).slice(0, 10);
        }
        if (focusedStepType === "app") {
            const apps = AppService.search(q) || [];
            const out = [];
            const limit = Math.min(12, apps.length);
            for (let i = 0; i < limit; i++) {
                const a = apps[i];
                if (!a || !a.name) continue;
                out.push({ cmd: a.name, desc: "" });
            }
            return out;
        }
        if (focusedStepType === "task") {
            const tasks = TaskRunnerService.tasks || [];
            const out = [];
            for (let i = 0; i < tasks.length; i++) {
                const t = tasks[i];
                if (!t) continue;
                const name = String(t.name || "");
                const cat = String(t.category || "Task");
                const cmd = String(t.command || "");
                if (!q || name.toLowerCase().includes(q) || cat.toLowerCase().includes(q) || cmd.toLowerCase().includes(q)) {
                    out.push({ cmd: name, desc: cat, taskId: t.id || "" });
                }
                if (out.length >= 12) break;
            }
            return out;
        }
        return [];
    }

    readonly property var filteredWorkflows: {
        const q = searchInput ? searchInput.text.toLowerCase().trim() : "";
        const all = WorkflowService.workflows || [];
        if (!q) return all;
        return all.filter(wf => {
            const name = (wf.name || "").toLowerCase();
            const sub = (wf.subtitle || "").toLowerCase();
            return name.includes(q) || sub.includes(q);
        });
    }

    readonly property var selectedWorkflow: {
        if (filteredWorkflows.length === 0) return null;
        const idx = Math.max(0, Math.min(selectedIndex, filteredWorkflows.length - 1));
        return filteredWorkflows[idx];
    }

    readonly property int realSelectedIndex: {
        if (!selectedWorkflow) return -1;
        const all = WorkflowService.workflows || [];
        for (let i = 0; i < all.length; i++) {
            if (all[i].id === selectedWorkflow.id) return i;
        }
        return -1;
    }

    function moveSelection(delta) {
        if (filteredWorkflows.length === 0) return;
        selectedIndex = Math.max(0, Math.min(filteredWorkflows.length - 1, selectedIndex + delta));
    }

    function stepTypeColor(t) {
        if (t === "bash") return Theme.accentAmber;
        if (t === "ipc") return Theme.accentCyan;
        if (t === "task") return Theme.accentRose;
        if (t === "app") return Theme.accentSky;
        if (t === "toggle") return Theme.accentViolet;
        if (t === "wait") return Theme.textSecondary;
        return Theme.accentEmerald;
    }

    function cycleIpcPreset(wfIdx, stepIdx, curVal) {
        const presets = WorkflowService.ipcPresets;
        let found = 0;
        for (let i = 0; i < presets.length; i++) {
            if (presets[i].cmd === curVal) {
                found = (i + 1) % presets.length;
                break;
            }
        }
        WorkflowService.updateStep(wfIdx, stepIdx, { value: presets[found].cmd });
    }

    function cycleTogglePreset(wfIdx, stepIdx, curKey) {
        const presets = WorkflowService.togglePresets;
        let found = 0;
        for (let i = 0; i < presets.length; i++) {
            if (presets[i].key === curKey) {
                found = (i + 1) % presets.length;
                break;
            }
        }
        const next = presets[found];
        WorkflowService.updateStep(wfIdx, stepIdx, { value: next.key, label: next.label });
    }

    onVisibleChanged: {
        if (visible) {
            draggingStepIndex = -1;
            focusedStepIndex = -1;
            focusedStepType = "";
            focusedStepQuery = "";
            TaskRunnerService.refresh();
            if (searchInput) searchInput.text = "";
            if (selectedIndex >= (WorkflowService.workflows || []).length) selectedIndex = 0;
            Qt.callLater(() => {
                if (searchInput) searchInput.forceActiveFocus();
            });
        }
    }

    // Full-screen Backdrop Scrim (identical to Omnibar)
    MouseArea {
        anchors.fill: parent
        onClicked: ShellState.workflowsOpen = false

        Rectangle {
            anchors.fill: parent
            color: "#000000"
            opacity: 0.68
        }
    }

    // ── 1. TOP CENTERED FLOATING PILL ────────────────────────────────────────
    Item {
        id: topPillContainer
        width: Math.min(780, wfWindow.width - 80)
        height: 92
        anchors.top: parent.top
        anchors.topMargin: 52
        anchors.horizontalCenter: parent.horizontalCenter

        MouseArea { anchors.fill: parent }

        Rectangle {
            anchors.fill: parent
            radius: 26
            color: ShellState.glassEnabled ? "transparent" : Theme.bgModal
            border.color: ShellState.glassEnabled ? "transparent" : Theme.borderGlow
            border.width: ShellState.glassEnabled ? 0 : 1

            LiquidGlassSurface {
                radius: 26
                visible: ShellState.glassEnabled
                accentColor: wfWindow.selectedWorkflow ? (wfWindow.selectedWorkflow.accent || Theme.accentCyan) : Theme.accentCyan
                showShadow: true
            }

            ColumnLayout {
                anchors.fill: parent
                anchors.leftMargin: 18
                anchors.rightMargin: 16
                anchors.topMargin: 10
                anchors.bottomMargin: 8
                spacing: 6

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 10

                    Icon {
                        name: "zap"
                        size: 17
                        color: wfWindow.selectedWorkflow ? (wfWindow.selectedWorkflow.accent || Theme.accentCyan) : Theme.accentCyan
                    }

                    TextInput {
                        id: searchInput
                        Layout.fillWidth: true
                        font.family: Theme.fontFamily
                        font.pixelSize: 15
                        color: Theme.textPrimary
                        clip: true
                        selectByMouse: true

                        onTextChanged: wfWindow.selectedIndex = 0

                        Keys.onUpPressed: wfWindow.moveSelection(-1)
                        Keys.onDownPressed: wfWindow.moveSelection(1)
                        Keys.onReturnPressed: {
                            if (wfWindow.realSelectedIndex >= 0) {
                                WorkflowService.runWorkflow(wfWindow.realSelectedIndex);
                            }
                        }
                        Keys.onEscapePressed: {
                            if (text.length > 0) text = "";
                            else ShellState.workflowsOpen = false;
                        }

                        Text {
                            text: "Search workflows or workspace profiles..."
                            font.family: Theme.fontFamily
                            font.pixelSize: 15
                            color: Theme.textMuted
                            opacity: 0.55
                            visible: searchInput.text.length === 0
                        }
                    }

                    Rectangle {
                        height: 22
                        radius: 11
                        implicitWidth: badgeTxt.implicitWidth + 14
                        color: Qt.rgba(Theme.accentViolet.r, Theme.accentViolet.g, Theme.accentViolet.b, 0.14)
                        border.color: Qt.rgba(Theme.accentViolet.r, Theme.accentViolet.g, Theme.accentViolet.b, 0.35)
                        border.width: 1

                        Text {
                            id: badgeTxt
                            anchors.centerIn: parent
                            text: "WORKFLOWS"
                            font.family: Theme.fontMono
                            font.pixelSize: 10
                            font.bold: true
                            color: Theme.textSecondary
                        }
                    }

                    Icon {
                        name: "x"
                        size: 14
                        color: Theme.textMuted
                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                if (searchInput.text.length > 0) searchInput.text = "";
                                else ShellState.workflowsOpen = false;
                            }
                        }
                    }
                }

                // Quick Top Chips
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 8

                    Rectangle {
                        height: 24
                        radius: 12
                        implicitWidth: newFlowRow.implicitWidth + 14
                        color: newFlowMouse.containsMouse ? Qt.rgba(Theme.accentCyan.r, Theme.accentCyan.g, Theme.accentCyan.b, 0.22) : Qt.rgba(1, 1, 1, 0.06)
                        border.color: Theme.accentCyan
                        border.width: 1

                        RowLayout {
                            id: newFlowRow
                            anchors.centerIn: parent
                            spacing: 5
                            Icon { name: "plus"; size: 11; color: Theme.accentCyan }
                            Text { text: "New Workflow"; font.family: Theme.fontMono; font.pixelSize: 10; font.bold: true; color: Theme.accentCyan }
                        }

                        MouseArea {
                            id: newFlowMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                if (searchInput.text.length > 0) searchInput.text = "";
                                wfWindow.selectedIndex = WorkflowService.createWorkflow();
                            }
                        }
                    }

                    Rectangle {
                        height: 24
                        radius: 12
                        visible: wfWindow.realSelectedIndex >= 0
                        implicitWidth: dupFlowRow.implicitWidth + 14
                        color: dupFlowMouse.containsMouse ? Theme.bgHover : Qt.rgba(1, 1, 1, 0.05)
                        border.color: Theme.borderDim
                        border.width: 1

                        RowLayout {
                            id: dupFlowRow
                            anchors.centerIn: parent
                            spacing: 5
                            Icon { name: "copy"; size: 11; color: Theme.textSecondary }
                            Text { text: "Duplicate"; font.family: Theme.fontMono; font.pixelSize: 10; color: Theme.textSecondary }
                        }

                        MouseArea {
                            id: dupFlowMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                if (wfWindow.realSelectedIndex >= 0) {
                                    wfWindow.selectedIndex = WorkflowService.duplicateWorkflow(wfWindow.realSelectedIndex);
                                }
                            }
                        }
                    }

                    Item { Layout.fillWidth: true }

                    Text {
                        text: "Drag ⋮⋮ to reorder steps  •  Enter to Run"
                        font.family: Theme.fontMono
                        font.pixelSize: 10
                        color: Theme.textMuted
                    }
                }
            }
        }
    }

    // ── 2. FULL-SCREEN FLOATING STAGE ────────────────────────────────────────
    RowLayout {
        id: mainStage
        width: Math.min(1140, wfWindow.width - 72)
        height: Math.min(580, wfWindow.height - 200)
        anchors.top: topPillContainer.bottom
        anchors.topMargin: 28
        anchors.horizontalCenter: parent.horizontalCenter
        spacing: 28

        // ── LEFT: Vertical Curved-Arc Carousel of Workflows ──────────────────
        Item {
            id: arcViewport
            Layout.preferredWidth: 420
            Layout.minimumWidth: 420
            Layout.maximumWidth: 420
            Layout.fillHeight: true
            clip: true

            MouseArea {
                anchors.fill: parent
                acceptedButtons: Qt.NoButton
                onWheel: wheel => {
                    if (wheel.angleDelta.y < 0) wfWindow.moveSelection(1);
                    else if (wheel.angleDelta.y > 0) wfWindow.moveSelection(-1);
                }
            }

            Repeater {
                model: wfWindow.filteredWorkflows
                delegate: Item {
                    id: arcItem
                    required property var modelData
                    required property int index

                    readonly property int diff: index - wfWindow.selectedIndex
                    readonly property int absDiff: Math.abs(diff)
                    readonly property bool isSelected: diff === 0
                    readonly property color itemAccent: modelData.accent || Theme.accentCyan
                    readonly property int enabledCount: {
                        const s = modelData.steps || [];
                        let c = 0;
                        for (let i = 0; i < s.length; i++) if (s[i].enabled !== false) c++;
                        return c;
                    }

                    readonly property real angleRad: Math.max(-1.25, Math.min(1.25, diff * 0.28))
                    readonly property real arcRadius: 210
                    readonly property real cardW: isSelected ? 344 : 310
                    readonly property real cardH: isSelected ? 74 : 60
                    readonly property real centerY: (arcViewport.height - cardH) / 2

                    visible: absDiff <= 4

                    width: cardW
                    height: cardH
                    x: 10 + (Math.cos(angleRad) * arcRadius - (arcRadius - 54))
                    y: centerY + (diff * 70 - (diff === 0 ? 0 : (diff > 0 ? 1 : -1) * (absDiff * (absDiff - 1) * 3.0)))
                    z: 30 - absDiff

                    scale: isSelected ? 1.0 : Math.max(0.76, 1.0 - absDiff * 0.065)
                    opacity: isSelected ? 1.0 : Math.max(0.14, 0.92 - absDiff * 0.19)

                    Behavior on x { NumberAnimation { duration: 190; easing.type: Easing.OutCubic } }
                    Behavior on y { NumberAnimation { duration: 190; easing.type: Easing.OutCubic } }
                    Behavior on scale { NumberAnimation { duration: 190; easing.type: Easing.OutCubic } }
                    Behavior on opacity { NumberAnimation { duration: 150 } }

                    Rectangle {
                        anchors.centerIn: parent
                        width: parent.width + 10
                        height: parent.height + 10
                        radius: 22
                        visible: arcItem.isSelected
                        color: arcItem.itemAccent
                        opacity: 0.16
                    }

                    Rectangle {
                        anchors.fill: parent
                        radius: 17
                        color: arcItem.isSelected
                            ? Qt.rgba(Theme.bgModal.r, Theme.bgModal.g, Theme.bgModal.b, 0.92)
                            : Qt.rgba(Theme.bgCard.r, Theme.bgCard.g, Theme.bgCard.b, 0.72)
                        border.color: arcItem.isSelected ? arcItem.itemAccent : Theme.borderDim
                        border.width: arcItem.isSelected ? 1.8 : 1

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: 14
                            anchors.rightMargin: 14
                            spacing: 12

                            Rectangle {
                                width: arcItem.isSelected ? 40 : 34
                                height: arcItem.isSelected ? 40 : 34
                                radius: 11
                                color: Qt.rgba(arcItem.itemAccent.r, arcItem.itemAccent.g, arcItem.itemAccent.b, 0.14)
                                border.color: Qt.rgba(arcItem.itemAccent.r, arcItem.itemAccent.g, arcItem.itemAccent.b, 0.35)
                                border.width: 1

                                Icon {
                                    anchors.centerIn: parent
                                    name: modelData.icon || "zap"
                                    size: arcItem.isSelected ? 18 : 15
                                    color: arcItem.itemAccent
                                }
                            }

                            ColumnLayout {
                                Layout.fillWidth: true
                                spacing: 2

                                Text {
                                    Layout.fillWidth: true
                                    text: modelData.name || "Workflow"
                                    font.family: Theme.fontFamily
                                    font.pixelSize: arcItem.isSelected ? 14 : 12
                                    font.bold: true
                                    color: Theme.textPrimary
                                    elide: Text.ElideRight
                                }

                                Text {
                                    Layout.fillWidth: true
                                    text: `${arcItem.enabledCount}/${(modelData.steps || []).length} steps active`
                                    font.family: Theme.fontMono
                                    font.pixelSize: 10
                                    color: Theme.textMuted
                                    elide: Text.ElideRight
                                }
                            }
                        }

                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: wfWindow.selectedIndex = arcItem.index
                        }
                    }
                }
            }
        }

        // ── RIGHT: Floating Liquid Glass Step-by-Step Pipeline Editor & Runner ──
        Rectangle {
            Layout.fillWidth: true
            Layout.minimumWidth: 560
            Layout.fillHeight: true
            radius: 26
            clip: true
            color: ShellState.glassEnabled ? "transparent" : Theme.bgModal
            border.color: ShellState.glassEnabled ? "transparent" : Theme.borderGlow
            border.width: ShellState.glassEnabled ? 0 : 1

            LiquidGlassSurface {
                radius: 26
                visible: ShellState.glassEnabled
                accentColor: wfWindow.selectedWorkflow ? (wfWindow.selectedWorkflow.accent || Theme.accentCyan) : Theme.accentCyan
                showShadow: true
            }

            MouseArea { anchors.fill: parent }

            ColumnLayout {
                anchors.fill: parent
                anchors.margins: 22
                spacing: 14
                visible: wfWindow.selectedWorkflow !== null

                // Workflow Header (Editable Title + Run / Stop / Delete)
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 10

                    Rectangle {
                        width: 40
                        height: 40
                        radius: 12
                        readonly property color wfCol: wfWindow.selectedWorkflow ? (wfWindow.selectedWorkflow.accent || Theme.accentCyan) : Theme.accentCyan
                        color: Qt.rgba(wfCol.r, wfCol.g, wfCol.b, 0.14)
                        border.color: Qt.rgba(wfCol.r, wfCol.g, wfCol.b, 0.35)
                        border.width: 1

                        Icon {
                            anchors.centerIn: parent
                            name: (wfWindow.selectedWorkflow && wfWindow.selectedWorkflow.icon) || "zap"
                            size: 18
                            color: parent.wfCol
                        }
                    }

                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 2

                        TextInput {
                            id: wfTitleInput
                            Layout.fillWidth: true
                            text: wfWindow.selectedWorkflow ? (wfWindow.selectedWorkflow.name || "") : ""
                            font.family: Theme.fontFamily
                            font.pixelSize: 17
                            font.bold: true
                            color: Theme.textPrimary
                            selectByMouse: true
                            onEditingFinished: {
                                if (wfWindow.realSelectedIndex >= 0 && text.trim().length > 0) {
                                    WorkflowService.renameWorkflow(wfWindow.realSelectedIndex, text.trim());
                                }
                            }
                        }

                        Text {
                            text: "Click title to rename • Drag ⋮⋮ to reorder • Toggle individual steps"
                            font.family: Theme.fontMono
                            font.pixelSize: 10
                            color: Theme.textMuted
                        }
                    }

                    // Delete Workflow Button
                    Rectangle {
                        width: 34
                        height: 34
                        radius: 10
                        color: delWfMouse.containsMouse ? Qt.rgba(Theme.accentRose.r, Theme.accentRose.g, Theme.accentRose.b, 0.20) : Qt.rgba(1, 1, 1, 0.05)
                        border.color: delWfMouse.containsMouse ? Theme.accentRose : Theme.borderDim
                        border.width: 1

                        Icon {
                            anchors.centerIn: parent
                            name: "trash-2"
                            size: 14
                            color: delWfMouse.containsMouse ? Theme.accentRose : Theme.textMuted
                        }

                        MouseArea {
                            id: delWfMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                if (wfWindow.realSelectedIndex >= 0) {
                                    wfWindow.selectedIndex = WorkflowService.deleteWorkflow(wfWindow.realSelectedIndex);
                                }
                            }
                        }
                    }

                    // Run / Stop Workflow CTA
                    Rectangle {
                        height: 34
                        radius: 10
                        implicitWidth: runRow.implicitWidth + 22
                        readonly property bool isRunningThis: WorkflowService.running && WorkflowService.runningWorkflowIndex === wfWindow.realSelectedIndex
                        readonly property color btnAccent: isRunningThis ? Theme.accentRose : Theme.accentEmerald
                        color: Qt.rgba(btnAccent.r, btnAccent.g, btnAccent.b, runMouse.containsMouse ? 0.30 : 0.20)
                        border.color: btnAccent
                        border.width: 1.2

                        RowLayout {
                            id: runRow
                            anchors.centerIn: parent
                            spacing: 6
                            Icon {
                                name: parent.parent.isRunningThis ? "x" : "play"
                                size: 12
                                color: parent.parent.btnAccent
                            }
                            Text {
                                text: parent.parent.isRunningThis ? "Stop" : "Run Workflow"
                                font.family: Theme.fontFamily
                                font.pixelSize: 12
                                font.bold: true
                                color: parent.parent.btnAccent
                            }
                        }

                        MouseArea {
                            id: runMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                if (parent.isRunningThis) {
                                    WorkflowService.stopWorkflow();
                                } else if (wfWindow.realSelectedIndex >= 0) {
                                    WorkflowService.runWorkflow(wfWindow.realSelectedIndex);
                                }
                            }
                        }
                    }
                }

                // Step-by-Step Drag-and-Drop Pipeline List
                ListView {
                    id: stepList
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    spacing: 8
                    clip: true
                    boundsBehavior: Flickable.StopAtBounds
                    model: wfWindow.selectedWorkflow ? (wfWindow.selectedWorkflow.steps || []) : []

                    ScrollBar.vertical: ScrollBar {
                        active: stepList.moving || stepList.flicking
                        policy: ScrollBar.AsNeeded
                    }

                    delegate: Rectangle {
                        id: stepCard
                        required property var modelData
                        required property int index

                        readonly property bool stepEnabled: modelData.enabled !== false
                        readonly property color typeAccent: wfWindow.stepTypeColor(modelData.type || "bash")
                        readonly property string runStatus: (WorkflowService.runningWorkflowIndex === wfWindow.realSelectedIndex)
                            ? (WorkflowService.stepStatuses[index] || "")
                            : ""
                        readonly property bool isDragging: wfWindow.draggingStepIndex === index

                        width: stepList.width - 6
                        height: 68
                        radius: 14
                        opacity: stepEnabled ? 1.0 : 0.45
                        color: isDragging
                            ? Qt.rgba(typeAccent.r, typeAccent.g, typeAccent.b, 0.16)
                            : (runStatus === "running"
                                ? Qt.rgba(Theme.accentAmber.r, Theme.accentAmber.g, Theme.accentAmber.b, 0.14)
                                : Qt.rgba(1, 1, 1, 0.045))
                        border.color: isDragging
                            ? typeAccent
                            : (runStatus === "running"
                                ? Theme.accentAmber
                                : (runStatus === "done"
                                    ? Theme.accentEmerald
                                    : (runStatus === "error" ? Theme.accentRose : Theme.borderDim)))
                        border.width: (isDragging || runStatus === "running" || runStatus === "done" || runStatus === "error") ? 1.5 : 1

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: 10
                            anchors.rightMargin: 10
                            spacing: 8

                            // Drag-and-Drop Grip + Step Number
                            Rectangle {
                                width: 32
                                height: 46
                                radius: 8
                                color: dragArea.containsMouse || stepCard.isDragging ? Qt.rgba(1, 1, 1, 0.08) : "transparent"

                                ColumnLayout {
                                    anchors.centerIn: parent
                                    spacing: 1
                                    Text {
                                        Layout.alignment: Qt.AlignHCenter
                                        text: "⋮⋮"
                                        font.family: Theme.fontMono
                                        font.pixelSize: 12
                                        color: Theme.textMuted
                                    }
                                    Text {
                                        Layout.alignment: Qt.AlignHCenter
                                        text: `${stepCard.index + 1}`
                                        font.family: Theme.fontMono
                                        font.pixelSize: 9
                                        font.bold: true
                                        color: stepCard.runStatus === "done" ? Theme.accentEmerald : (stepCard.runStatus === "running" ? Theme.accentAmber : Theme.textMuted)
                                    }
                                }

                                MouseArea {
                                    id: dragArea
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.SizeVerCursor
                                    property real pressY: 0

                                    onPressed: mouse => {
                                        wfWindow.draggingStepIndex = stepCard.index;
                                        pressY = mouse.y;
                                    }
                                    onPositionChanged: mouse => {
                                        if (!pressed || wfWindow.draggingStepIndex < 0 || wfWindow.realSelectedIndex < 0) return;
                                        const dy = mouse.y - pressY;
                                        const threshold = 38;
                                        const total = (wfWindow.selectedWorkflow.steps || []).length;
                                        if (dy > threshold && wfWindow.draggingStepIndex < total - 1) {
                                            const fromIdx = wfWindow.draggingStepIndex;
                                            const toIdx = fromIdx + 1;
                                            wfWindow.draggingStepIndex = toIdx;
                                            WorkflowService.moveStep(wfWindow.realSelectedIndex, fromIdx, toIdx);
                                            pressY = mouse.y;
                                        } else if (dy < -threshold && wfWindow.draggingStepIndex > 0) {
                                            const fromIdx = wfWindow.draggingStepIndex;
                                            const toIdx = fromIdx - 1;
                                            wfWindow.draggingStepIndex = toIdx;
                                            WorkflowService.moveStep(wfWindow.realSelectedIndex, fromIdx, toIdx);
                                            pressY = mouse.y;
                                        }
                                    }
                                    onReleased: wfWindow.draggingStepIndex = -1
                                    onCanceled: wfWindow.draggingStepIndex = -1
                                }
                            }

                            // Step Type Badge (Click to cycle Toggle presets if type === "toggle")
                            Rectangle {
                                height: 26
                                radius: 8
                                implicitWidth: typeTxt.implicitWidth + 14
                                color: Qt.rgba(stepCard.typeAccent.r, stepCard.typeAccent.g, stepCard.typeAccent.b, 0.16)
                                border.color: Qt.rgba(stepCard.typeAccent.r, stepCard.typeAccent.g, stepCard.typeAccent.b, 0.45)
                                border.width: 1

                                Text {
                                    id: typeTxt
                                    anchors.centerIn: parent
                                    text: (modelData.type || "bash").toUpperCase()
                                    font.family: Theme.fontMono
                                    font.pixelSize: 10
                                    font.bold: true
                                    color: stepCard.typeAccent
                                }

                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: (modelData.type === "toggle" || modelData.type === "ipc") ? Qt.PointingHandCursor : Qt.ArrowCursor
                                    onClicked: {
                                        if (wfWindow.realSelectedIndex < 0) return;
                                        if (modelData.type === "toggle") {
                                            wfWindow.cycleTogglePreset(wfWindow.realSelectedIndex, stepCard.index, modelData.value || "");
                                        } else if (modelData.type === "ipc") {
                                            wfWindow.cycleIpcPreset(wfWindow.realSelectedIndex, stepCard.index, modelData.value || "");
                                        }
                                    }
                                }
                            }

                            // Step Editable Payload
                            ColumnLayout {
                                Layout.fillWidth: true
                                spacing: 2

                                TextInput {
                                    Layout.fillWidth: true
                                    visible: modelData.type !== "toggle"
                                    text: modelData.value || ""
                                    font.family: Theme.fontMono
                                    font.pixelSize: 12
                                    color: Theme.textPrimary
                                    clip: true
                                    selectByMouse: true

                                    Text {
                                        visible: parent.text.length === 0
                                        text: modelData.type === "task"
                                            ? "Pick a Task Runner task below..."
                                            : (modelData.type === "app"
                                                ? "Type app name..."
                                                : (modelData.type === "ipc" ? "target method..." : "Enter value..."))
                                        font.family: Theme.fontMono
                                        font.pixelSize: 11
                                        color: Theme.textMuted
                                        opacity: 0.55
                                    }
                                    onActiveFocusChanged: {
                                        if (activeFocus) {
                                            wfWindow.focusedStepIndex = stepCard.index;
                                            wfWindow.focusedStepType = modelData.type || "";
                                            wfWindow.focusedStepQuery = text;
                                        }
                                    }
                                    onTextChanged: {
                                        if (activeFocus) {
                                            wfWindow.focusedStepIndex = stepCard.index;
                                            wfWindow.focusedStepType = modelData.type || "";
                                            wfWindow.focusedStepQuery = text;
                                        }
                                    }
                                    onEditingFinished: {
                                        if (wfWindow.realSelectedIndex >= 0) {
                                            WorkflowService.updateStep(wfWindow.realSelectedIndex, stepCard.index, { value: text });
                                        }
                                    }
                                }

                                Text {
                                    Layout.fillWidth: true
                                    visible: modelData.type === "toggle"
                                    text: WorkflowService.toggleLabel(modelData.value) + "  (click TOGGLE to cycle)"
                                    font.family: Theme.fontMono
                                    font.pixelSize: 11
                                    color: Theme.textPrimary
                                    elide: Text.ElideRight
                                }

                                Text {
                                    Layout.fillWidth: true
                                    text: modelData.type === "bash"
                                        ? "Shell command (sh -c)"
                                        : (modelData.type === "ipc"
                                            ? "qs -c antigravity ipc call <target> <fn> (click IPC to cycle)"
                                            : (modelData.type === "task"
                                                ? "Task Runner task (type or pick from Task Runner)"
                                                : (modelData.type === "app"
                                                ? `App command • Workspace ${modelData.workspace > 0 ? modelData.workspace : "Current"} (click WS badge)`
                                                : (modelData.type === "wait"
                                                    ? "Delay in seconds"
                                                    : (modelData.type === "osd" ? "On-screen display message" : "Built-in shell/system action")))))
                                    font.family: Theme.fontMono
                                    font.pixelSize: 9
                                    color: Theme.textMuted
                                    elide: Text.ElideRight
                                }
                            }

                            // Workspace Cycle Pill (for APP steps)
                            Rectangle {
                                visible: modelData.type === "app"
                                height: 24
                                radius: 7
                                implicitWidth: wsTxt.implicitWidth + 12
                                color: Qt.rgba(Theme.accentSky.r, Theme.accentSky.g, Theme.accentSky.b, 0.14)
                                border.color: Theme.borderDim
                                border.width: 1

                                Text {
                                    id: wsTxt
                                    anchors.centerIn: parent
                                    text: (modelData.workspace || 0) > 0 ? `WS ${modelData.workspace}` : "WS •"
                                    font.family: Theme.fontMono
                                    font.pixelSize: 10
                                    color: Theme.accentSky
                                }

                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        if (wfWindow.realSelectedIndex >= 0) {
                                            const cur = Number(modelData.workspace || 0);
                                            const nxt = (cur + 1) % 10;
                                            WorkflowService.updateStep(wfWindow.realSelectedIndex, stepCard.index, { workspace: nxt });
                                        }
                                    }
                                }
                            }

                            // Enable/Disable Step Switch
                            Rectangle {
                                width: 34
                                height: 18
                                radius: 9
                                color: stepCard.stepEnabled ? Qt.rgba(Theme.accentEmerald.r, Theme.accentEmerald.g, Theme.accentEmerald.b, 0.35) : Theme.bgSurface
                                border.color: stepCard.stepEnabled ? Theme.accentEmerald : Theme.borderDim
                                border.width: 1

                                Rectangle {
                                    width: 12
                                    height: 12
                                    radius: 6
                                    anchors.verticalCenter: parent.verticalCenter
                                    x: stepCard.stepEnabled ? 19 : 3
                                    color: stepCard.stepEnabled ? Theme.accentEmerald : Theme.textMuted
                                    Behavior on x { NumberAnimation { duration: 140 } }
                                }

                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        if (wfWindow.realSelectedIndex >= 0) {
                                            WorkflowService.toggleStep(wfWindow.realSelectedIndex, stepCard.index);
                                        }
                                    }
                                }
                            }

                            // Delete Step Button
                            Rectangle {
                                width: 24
                                height: 24
                                radius: 6
                                color: delStepMouse.containsMouse ? Qt.rgba(Theme.accentRose.r, Theme.accentRose.g, Theme.accentRose.b, 0.2) : "transparent"

                                Icon {
                                    anchors.centerIn: parent
                                    name: "x"
                                    size: 12
                                    color: delStepMouse.containsMouse ? Theme.accentRose : Theme.textMuted
                                }

                                MouseArea {
                                    id: delStepMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        if (wfWindow.realSelectedIndex >= 0) {
                                            WorkflowService.deleteStep(wfWindow.realSelectedIndex, stepCard.index);
                                        }
                                    }
                                }
                            }
                        }
                    }
                }

                // Live Suggestions Strip (appears when editing an IPC or APP step)
                Rectangle {
                    Layout.fillWidth: true
                    visible: wfWindow.stepSuggestions.length > 0 && wfWindow.focusedStepIndex >= 0
                    implicitHeight: suggCol.implicitHeight + 16
                    radius: 12
                    color: Qt.rgba(0, 0, 0, 0.36)
                    border.color: wfWindow.focusedStepType === "ipc" ? Theme.accentCyan : Theme.accentSky
                    border.width: 1

                    ColumnLayout {
                        id: suggCol
                        anchors.fill: parent
                        anchors.margins: 8
                        spacing: 6

                        RowLayout {
                            Layout.fillWidth: true
                            Text {
                                text: wfWindow.focusedStepType === "ipc"
                                    ? "IPC SUGGESTIONS (CLICK TO APPLY)"
                                    : (wfWindow.focusedStepType === "task"
                                        ? `TASK RUNNER TASKS (${(TaskRunnerService.tasks || []).length} TOTAL • CLICK TO APPLY)`
                                        : `INSTALLED APPS (${(AppService.allApps || []).length} TOTAL • CLICK TO APPLY)`)
                                font.family: Theme.fontMono
                                font.pixelSize: 9
                                font.bold: true
                                color: wfWindow.focusedStepType === "ipc" ? Theme.accentCyan : Theme.accentSky
                            }
                            Item { Layout.fillWidth: true }
                            Text {
                                text: "Hide"
                                font.family: Theme.fontMono
                                font.pixelSize: 9
                                color: Theme.textMuted
                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: wfWindow.focusedStepIndex = -1
                                }
                            }
                        }

                        Flow {
                            Layout.fillWidth: true
                            spacing: 6

                            Repeater {
                                model: wfWindow.stepSuggestions
                                delegate: Rectangle {
                                    required property var modelData
                                    height: 24
                                    radius: 8
                                    implicitWidth: sgRow.implicitWidth + 14
                                    color: sgMouse.containsMouse ? Qt.rgba(Theme.accentCyan.r, Theme.accentCyan.g, Theme.accentCyan.b, 0.22) : Qt.rgba(1, 1, 1, 0.06)
                                    border.color: sgMouse.containsMouse ? Theme.accentCyan : Theme.borderDim
                                    border.width: 1

                                    RowLayout {
                                        id: sgRow
                                        anchors.centerIn: parent
                                        spacing: 6
                                        Text {
                                            text: modelData.cmd
                                            font.family: Theme.fontMono
                                            font.pixelSize: 10
                                            font.bold: true
                                            color: Theme.textPrimary
                                        }
                                        Text {
                                            visible: (modelData.desc || "").length > 0
                                            text: modelData.desc
                                            font.family: Theme.fontFamily
                                            font.pixelSize: 10
                                            color: Theme.textMuted
                                        }
                                    }

                                    MouseArea {
                                        id: sgMouse
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: {
                                            if (wfWindow.realSelectedIndex >= 0 && wfWindow.focusedStepIndex >= 0) {
                                                const patch = { value: modelData.cmd };
                                                if (modelData.taskId !== undefined) patch.taskId = modelData.taskId;
                                                WorkflowService.updateStep(wfWindow.realSelectedIndex, wfWindow.focusedStepIndex, patch);
                                                wfWindow.focusedStepIndex = -1;
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }
                }

                // Live Bash Output Strip (appears when a bash step prints output/error)
                Rectangle {
                    Layout.fillWidth: true
                    visible: WorkflowService.lastOutput.length > 0 || WorkflowService.lastError.length > 0
                    height: 52
                    radius: 10
                    color: Qt.rgba(0, 0, 0, 0.35)
                    border.color: WorkflowService.lastError.length > 0 ? Theme.accentRose : Theme.borderDim
                    border.width: 1

                    Text {
                        anchors.fill: parent
                        anchors.margins: 8
                        text: WorkflowService.lastError.length > 0 ? WorkflowService.lastError : WorkflowService.lastOutput
                        font.family: Theme.fontMono
                        font.pixelSize: 10
                        color: WorkflowService.lastError.length > 0 ? Theme.accentRose : Theme.accentEmerald
                        wrapMode: Text.WrapAnywhere
                        elide: Text.ElideRight
                    }
                }

                // "+ Add Step" Action Bar (Flow so all buttons always fit cleanly)
                Flow {
                    Layout.fillWidth: true
                    spacing: 8

                    Text {
                        height: 28
                        verticalAlignment: Text.AlignVCenter
                        text: "ADD STEP:"
                        font.family: Theme.fontMono
                        font.pixelSize: 10
                        font.bold: true
                        color: Theme.textMuted
                    }

                    Repeater {
                        model: [
                            { type: "bash",   label: "+ Bash",   accent: Theme.accentAmber },
                            { type: "ipc",    label: "+ IPC",    accent: Theme.accentCyan },
                            { type: "task",   label: "+ Task",   accent: Theme.accentRose },
                            { type: "app",    label: "+ App",    accent: Theme.accentSky },
                            { type: "toggle", label: "+ Toggle", accent: Theme.accentViolet },
                            { type: "wait",   label: "+ Wait",   accent: Theme.textSecondary },
                            { type: "osd",    label: "+ OSD",    accent: Theme.accentEmerald }
                        ]
                        delegate: Rectangle {
                            required property var modelData
                            height: 28
                            radius: 9
                            implicitWidth: addTxt.implicitWidth + 16
                            color: addStepMouse.containsMouse
                                ? Qt.rgba(modelData.accent.r, modelData.accent.g, modelData.accent.b, 0.22)
                                : Qt.rgba(1, 1, 1, 0.05)
                            border.color: addStepMouse.containsMouse ? modelData.accent : Theme.borderDim
                            border.width: 1

                            Text {
                                id: addTxt
                                anchors.centerIn: parent
                                text: modelData.label
                                font.family: Theme.fontMono
                                font.pixelSize: 11
                                font.bold: true
                                color: modelData.accent
                            }

                            MouseArea {
                                id: addStepMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    if (wfWindow.realSelectedIndex >= 0) {
                                        WorkflowService.addStep(wfWindow.realSelectedIndex, modelData.type);
                                        const steps = (wfWindow.selectedWorkflow && wfWindow.selectedWorkflow.steps) || [];
                                        const newIdx = Math.max(0, steps.length - 1);
                                        if (modelData.type === "task" || modelData.type === "ipc" || modelData.type === "app") {
                                            wfWindow.focusedStepIndex = newIdx;
                                            wfWindow.focusedStepType = modelData.type;
                                            wfWindow.focusedStepQuery = "";
                                        }
                                        stepList.positionViewAtEnd();
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
