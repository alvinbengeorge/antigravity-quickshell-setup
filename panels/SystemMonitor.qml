import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import Quickshell
import Quickshell.Wayland
import "../theme"
import "../services"
import "../components"

PanelWindow {
    id: monitorWindow

    visible: ShellState.systemMonitorOpen
    color: "transparent"

    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }

    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.namespace: "quickshell:systemmonitor"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: ShellState.systemMonitorOpen ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None

    // Top curved-arc metric index: 0 = CPU, 1 = RAM, 2 = SWAP, 3 = NET, 4 = GPU0
    property int metricIndex: 1
    // "metric" = show live graph for active top-arc metric; "process" = show full details of selected process
    property string rightMode: "metric"
    property int selectedProcessIndex: -1
    property string confirmKillPid: ""
    property string copyFeedback: ""

    readonly property var metricsModel: [
        { id: "cpu",  label: "CPU",  title: "CPU Usage",    icon: "cpu",        accent: Theme.accentEmerald },
        { id: "ram",  label: "RAM",  title: "Memory (RAM)", icon: "layers",     accent: Theme.accentSky },
        { id: "swap", label: "SWAP", title: "Swap Disk",    icon: "hard-drive", accent: Theme.accentAmber },
        { id: "net",  label: "NET",  title: "Network I/O",  icon: "wifi",       accent: Theme.accentCyan },
        { id: "gpu0", label: "GPU0", title: "GPU0 Usage",   icon: "sparkles",   accent: Theme.accentViolet }
    ]

    readonly property var activeMetric: metricsModel[Math.max(0, Math.min(metricsModel.length - 1, metricIndex))]
    readonly property string activeTab: activeMetric.id

    readonly property var filteredItems: {
        const q = searchInput ? searchInput.text.toLowerCase().trim() : "";
        let rawList = [];

        if (activeTab === "cpu") rawList = SystemMonitorService.topByCpu || [];
        else if (activeTab === "swap") rawList = SystemMonitorService.topBySwap || [];
        else rawList = SystemMonitorService.topByMem || [];

        if (!q) return rawList;

        return rawList.filter(item => {
            const name = (item.name || "").toLowerCase();
            const cat = (item.category || "").toLowerCase();
            const cmd = (item.command || "").toLowerCase();
            const pidStr = String(item.pid || "");
            return name.includes(q) || cat.includes(q) || cmd.includes(q) || pidStr.includes(q);
        });
    }

    readonly property var selectedProcess: {
        if (selectedProcessIndex < 0 || selectedProcessIndex >= filteredItems.length) return null;
        return filteredItems[selectedProcessIndex];
    }

    function selectMetric(idx) {
        metricIndex = Math.max(0, Math.min(metricsModel.length - 1, idx));
        rightMode = "metric";
        selectedProcessIndex = -1;
        confirmKillPid = "";
    }

    function moveMetric(delta) {
        selectMetric((metricIndex + delta + metricsModel.length) % metricsModel.length);
    }

    function selectProcess(idx) {
        if (idx < 0 || idx >= filteredItems.length) return;
        selectedProcessIndex = idx;
        rightMode = "process";
        confirmKillPid = "";
        const item = filteredItems[idx];
        if (item && item.pid) {
            SystemMonitorService.inspectProcess(item.pid);
        }
        processList.positionViewAtIndex(selectedProcessIndex, ListView.Contain);
    }

    function moveProcessSelection(delta) {
        if (filteredItems.length === 0) return;
        let next = selectedProcessIndex + delta;
        if (selectedProcessIndex < 0) next = delta > 0 ? 0 : filteredItems.length - 1;
        next = Math.max(0, Math.min(filteredItems.length - 1, next));
        selectProcess(next);
    }

    function flashCopied(label) {
        copyFeedback = label;
        copyFeedbackTimer.restart();
    }

    function syncInitialTab(tab) {
        if (tab === "cpu") metricIndex = 0;
        else if (tab === "swap") metricIndex = 2;
        else metricIndex = 1;
        rightMode = "metric";
        selectedProcessIndex = -1;
    }

    Timer {
        id: copyFeedbackTimer
        interval: 1800
        onTriggered: monitorWindow.copyFeedback = ""
    }

    onVisibleChanged: {
        if (visible) {
            confirmKillPid = "";
            copyFeedback = "";
            if (searchInput) searchInput.text = "";
            syncInitialTab(ShellState.systemMonitorInitialTab || "ram");
            SystemMonitorService.refresh();
            Qt.callLater(() => {
                if (searchInput) searchInput.forceActiveFocus();
            });
        }
    }

    Connections {
        target: ShellState
        function onSystemMonitorInitialTabChanged() {
            if (ShellState.systemMonitorInitialTab) {
                monitorWindow.syncInitialTab(ShellState.systemMonitorInitialTab);
            }
        }
    }

    // Live Area Graph Canvas
    component TelemetryGraphCanvas: Canvas {
        id: graph
        property var values: []
        property color strokeColor: Theme.accentSky

        onValuesChanged: requestPaint()
        onStrokeColorChanged: requestPaint()
        onWidthChanged: requestPaint()
        onHeightChanged: requestPaint()

        onPaint: {
            const ctx = getContext("2d");
            ctx.clearRect(0, 0, width, height);
            if (width <= 8 || height <= 8) return;

            const padL = 34;
            const padR = 10;
            const padT = 10;
            const padB = 12;
            const plotW = Math.max(10, width - padL - padR);
            const plotH = Math.max(10, height - padT - padB);

            ctx.font = "10px monospace";
            ctx.textBaseline = "middle";
            const levels = [0, 25, 50, 75, 100];
            for (let l = 0; l < levels.length; l++) {
                const pct = levels[l];
                const gy = padT + plotH - (pct / 100) * plotH;
                ctx.beginPath();
                ctx.moveTo(padL, gy);
                ctx.lineTo(padL + plotW, gy);
                ctx.lineWidth = 1;
                ctx.strokeStyle = "rgba(255, 255, 255, 0.08)";
                ctx.stroke();

                ctx.fillStyle = "rgba(255, 255, 255, 0.42)";
                ctx.fillText(pct + "%", 2, gy);
            }

            const pts = values || [];
            if (pts.length < 2) return;

            const n = pts.length;
            const stepX = plotW / Math.max(1, n - 1);

            ctx.beginPath();
            for (let i = 0; i < n; i++) {
                const v = Math.max(0, Math.min(100, Number(pts[i] || 0)));
                const px = padL + i * stepX;
                const py = padT + plotH - (v / 100) * plotH;
                if (i === 0) ctx.moveTo(px, py);
                else ctx.lineTo(px, py);
            }

            ctx.lineWidth = 2.4;
            ctx.strokeStyle = strokeColor;
            ctx.lineJoin = "round";
            ctx.lineCap = "round";
            ctx.stroke();

            ctx.lineTo(padL + (n - 1) * stepX, padT + plotH);
            ctx.lineTo(padL, padT + plotH);
            ctx.closePath();
            const grad = ctx.createLinearGradient(0, padT, 0, padT + plotH);
            grad.addColorStop(0, Qt.rgba(strokeColor.r, strokeColor.g, strokeColor.b, 0.34));
            grad.addColorStop(1, Qt.rgba(strokeColor.r, strokeColor.g, strokeColor.b, 0.02));
            ctx.fillStyle = grad;
            ctx.fill();

            const lastVal = Math.max(0, Math.min(100, Number(pts[n - 1] || 0)));
            const endX = padL + (n - 1) * stepX;
            const endY = padT + plotH - (lastVal / 100) * plotH;
            ctx.beginPath();
            ctx.arc(endX, endY, 4.5, 0, Math.PI * 2);
            ctx.fillStyle = strokeColor;
            ctx.fill();
        }
    }

    // Full-screen Backdrop Scrim (identical to Omnibar)
    MouseArea {
        anchors.fill: parent
        onClicked: {
            if (monitorWindow.confirmKillPid !== "") {
                monitorWindow.confirmKillPid = "";
            } else {
                ShellState.systemMonitorOpen = false;
            }
        }

        Rectangle {
            anchors.fill: parent
            color: "#000000"
            opacity: 0.68
        }
    }

    // ── 1. TOP CENTERED FLOATING PILL (Omnibar-style) ────────────────────────
    Item {
        id: topPillContainer
        width: Math.min(760, monitorWindow.width - 80)
        height: 92
        anchors.top: parent.top
        anchors.topMargin: 52
        anchors.horizontalCenter: parent.horizontalCenter

        MouseArea { anchors.fill: parent }

        Rectangle {
            id: headerPillCard
            anchors.fill: parent
            radius: 26
            readonly property bool hdrLight: smGlass.effectiveLightBackdrop
            readonly property color hdrText: hdrLight ? "#0F172A" : Theme.textPrimary
            readonly property color hdrSub: hdrLight ? "#1E293B" : Theme.textSecondary
            readonly property color hdrMuted: hdrLight ? "#334155" : Theme.textMuted
            readonly property color hdrBorder: hdrLight ? Qt.rgba(0.06, 0.09, 0.16, 0.24) : Theme.borderDim
            readonly property color hdrChipBg: hdrLight ? Qt.rgba(0.06, 0.09, 0.16, 0.08) : Qt.rgba(1, 1, 1, 0.05)
            readonly property color hdrHover: hdrLight ? Qt.rgba(0.06, 0.09, 0.16, 0.15) : Theme.bgHover
            function hdrAccent(c) { return hdrLight ? Qt.darker(c, 2.2) : c; }

            color: ShellState.glassEnabled ? "transparent" : Theme.bgModal
            border.color: ShellState.glassEnabled ? "transparent" : Theme.borderGlow
            border.width: ShellState.glassEnabled ? 0 : 1

            LiquidGlassSurface {
                id: smGlass
                radius: 26
                visible: ShellState.glassEnabled
                textProtection: true
                accentColor: monitorWindow.activeMetric.accent
                showShadow: true
            }

            ColumnLayout {
                anchors.fill: parent
                anchors.leftMargin: 18
                anchors.rightMargin: 16
                anchors.topMargin: 10
                anchors.bottomMargin: 8
                spacing: 6

                // Search Row
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 10

                    Icon {
                        name: "activity"
                        size: 17
                        color: headerPillCard.hdrAccent(monitorWindow.activeMetric.accent)
                    }

                    TextInput {
                        id: searchInput
                        Layout.fillWidth: true
                        font.family: Theme.fontFamily
                        font.pixelSize: 15
                        color: headerPillCard.hdrText
                        clip: true
                        selectByMouse: true

                        onTextChanged: {
                            if (monitorWindow.selectedProcessIndex >= monitorWindow.filteredItems.length) {
                                monitorWindow.selectedProcessIndex = monitorWindow.filteredItems.length > 0 ? 0 : -1;
                            }
                        }

                        Keys.onLeftPressed: {
                            if (text.length === 0) monitorWindow.moveMetric(-1);
                        }
                        Keys.onRightPressed: {
                            if (text.length === 0) monitorWindow.moveMetric(1);
                        }
                        Keys.onUpPressed: monitorWindow.moveProcessSelection(-1)
                        Keys.onDownPressed: monitorWindow.moveProcessSelection(1)
                        Keys.onEscapePressed: {
                            if (monitorWindow.confirmKillPid !== "") {
                                monitorWindow.confirmKillPid = "";
                            } else if (monitorWindow.rightMode === "process") {
                                monitorWindow.rightMode = "metric";
                                monitorWindow.selectedProcessIndex = -1;
                            } else if (text.length > 0) {
                                text = "";
                            } else {
                                ShellState.systemMonitorOpen = false;
                            }
                        }

                        Text {
                            text: "Filter processes, commands, or PIDs..."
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
                        implicitWidth: livePillRow.implicitWidth + 14
                        color: Qt.rgba(monitorWindow.activeMetric.accent.r, monitorWindow.activeMetric.accent.g, monitorWindow.activeMetric.accent.b, 0.14)
                        border.color: Qt.rgba(monitorWindow.activeMetric.accent.r, monitorWindow.activeMetric.accent.g, monitorWindow.activeMetric.accent.b, 0.35)
                        border.width: 1

                        RowLayout {
                            id: livePillRow
                            anchors.centerIn: parent
                            spacing: 5
                            Rectangle {
                                width: 6; height: 6; radius: 3
                                color: SystemMonitorService.loading ? Theme.accentAmber : Theme.accentEmerald
                            }
                            Text {
                                text: `SYSMON • ${SystemMonitorService.lastUpdated}`
                                font.family: Theme.fontMono
                                font.pixelSize: 10
                                font.bold: true
                                color: headerPillCard.hdrSub
                            }
                        }
                    }

                    Icon {
                        name: "x"
                        size: 14
                        color: headerPillCard.hdrMuted
                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                if (searchInput.text.length > 0) searchInput.text = "";
                                else ShellState.systemMonitorOpen = false;
                            }
                        }
                    }
                }

                // Quick Action Chips Row (like Omnibar's @file / @time chips)
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 8

                    // CPU / RAM / SWAP / NET / GPU0 quick chips + btop + Drop Caches
                    Repeater {
                        model: monitorWindow.metricsModel
                        delegate: Rectangle {
                            required property var modelData
                            required property int index
                            readonly property bool active: monitorWindow.metricIndex === index && monitorWindow.rightMode === "metric"
                            height: 24
                            radius: 12
                            implicitWidth: chipRow.implicitWidth + 16
                            color: active
                                ? Qt.rgba(modelData.accent.r, modelData.accent.g, modelData.accent.b, headerPillCard.hdrLight ? 0.24 : 0.22)
                                : (chipMouse.containsMouse ? headerPillCard.hdrHover : headerPillCard.hdrChipBg)
                            border.color: active ? headerPillCard.hdrAccent(modelData.accent) : headerPillCard.hdrBorder
                            border.width: 1

                            RowLayout {
                                id: chipRow
                                anchors.centerIn: parent
                                spacing: 5
                                Icon { name: modelData.icon; size: 11; color: headerPillCard.hdrAccent(modelData.accent) }
                                Text {
                                    text: modelData.label
                                    font.family: Theme.fontMono
                                    font.pixelSize: 10
                                    font.bold: active
                                    color: active ? headerPillCard.hdrAccent(modelData.accent) : headerPillCard.hdrSub
                                }
                            }

                            MouseArea {
                                id: chipMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: monitorWindow.selectMetric(index)
                            }
                        }
                    }

                    // Memory Pressure Badge
                    Rectangle {
                        height: 24
                        radius: 12
                        visible: (SystemMonitorService.ram.used_percent || 0) >= 85 || (SystemMonitorService.swap.used_percent || 0) >= 60
                        implicitWidth: pressureTxt.implicitWidth + 14
                        color: Qt.rgba(Theme.accentRose.r, Theme.accentRose.g, Theme.accentRose.b, 0.20)
                        border.color: headerPillCard.hdrAccent(Theme.accentRose)
                        border.width: 1

                        Text {
                            id: pressureTxt
                            anchors.centerIn: parent
                            text: "HIGH SWAP/RAM"
                            font.family: Theme.fontMono
                            font.pixelSize: 10
                            font.bold: true
                            color: headerPillCard.hdrAccent(Theme.accentRose)
                        }
                    }

                    Item { Layout.fillWidth: true }

                    // Drop Caches Chip
                    Rectangle {
                        height: 24
                        radius: 12
                        implicitWidth: dcRow.implicitWidth + 14
                        color: dcMouse.containsMouse ? headerPillCard.hdrHover : headerPillCard.hdrChipBg
                        border.color: headerPillCard.hdrBorder
                        border.width: 1

                        RowLayout {
                            id: dcRow
                            anchors.centerIn: parent
                            spacing: 5
                            Icon { name: "trash-2"; size: 11; color: headerPillCard.hdrAccent(Theme.accentAmber) }
                            Text { text: "Drop Caches"; font.family: Theme.fontMono; font.pixelSize: 10; color: headerPillCard.hdrSub }
                        }

                        MouseArea {
                            id: dcMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: SystemMonitorService.dropCaches()
                        }
                    }

                    // btop in Kitty Chip
                    Rectangle {
                        height: 24
                        radius: 12
                        implicitWidth: btopRow.implicitWidth + 14
                        color: btopMouse.containsMouse ? Qt.rgba(Theme.accentViolet.r, Theme.accentViolet.g, Theme.accentViolet.b, 0.22) : headerPillCard.hdrChipBg
                        border.color: btopMouse.containsMouse ? headerPillCard.hdrAccent(Theme.accentViolet) : headerPillCard.hdrBorder
                        border.width: 1

                        RowLayout {
                            id: btopRow
                            anchors.centerIn: parent
                            spacing: 5
                            Icon { name: "terminal"; size: 11; color: headerPillCard.hdrAccent(Theme.accentViolet) }
                            Text { text: "btop"; font.family: Theme.fontMono; font.pixelSize: 10; font.bold: true; color: headerPillCard.hdrText }
                        }

                        MouseArea {
                            id: btopMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                ShellState.systemMonitorOpen = false;
                                SystemMonitorService.openBtop();
                            }
                        }
                    }
                }
            }
        }
    }

    // ── 2. FULL-SCREEN FLOATING STAGE (No outer card, identical to Omnibar) ──
    RowLayout {
        id: mainStage
        width: Math.min(1100, monitorWindow.width - 72)
        height: Math.min(580, monitorWindow.height - 200)
        anchors.top: topPillContainer.bottom
        anchors.topMargin: 28
        anchors.horizontalCenter: parent.horizontalCenter
        spacing: 28

        // ── LEFT FLOATING COLUMN: Top Vertical Curved-Arc (CPU/RAM/SWAP) + Non-Arc Individual Cards ──
        ColumnLayout {
            Layout.preferredWidth: 430
            Layout.minimumWidth: 430
            Layout.maximumWidth: 430
            Layout.fillHeight: true
            spacing: 12

            // TOP: Floating Vertical Curved-Arc (CPU, RAM, SWAP)
            Item {
                id: topArcViewport
                Layout.fillWidth: true
                Layout.preferredHeight: 215
                clip: true

                MouseArea {
                    anchors.fill: parent
                    acceptedButtons: Qt.NoButton
                    onWheel: wheel => {
                        if (wheel.angleDelta.y < 0) monitorWindow.moveMetric(1);
                        else monitorWindow.moveMetric(-1);
                    }
                }

                Repeater {
                    model: monitorWindow.metricsModel
                    delegate: Item {
                        id: metricArcItem
                        required property var modelData
                        required property int index

                        readonly property int diff: index - monitorWindow.metricIndex
                        readonly property int absDiff: Math.abs(diff)
                        readonly property bool isSelected: diff === 0

                        readonly property string metricValText: {
                            if (modelData.id === "cpu") return `${(SystemMonitorService.cpu.percent || 0).toFixed(1)}%`;
                            if (modelData.id === "swap") return `${SystemMonitorService.swap.used_percent || 0}%`;
                            if (modelData.id === "net") return SystemMonitorService.net.down_str || "0 B/s";
                            if (modelData.id === "gpu0") return SystemStats.gpu0Percent >= 0 ? `${SystemStats.gpu0Percent}%` : "N/A";
                            return `${SystemMonitorService.ram.used_percent || 0}%`;
                        }

                        readonly property string metricSubText: {
                            if (modelData.id === "cpu") return `${SystemMonitorService.cpu.cores} Cores • Load ${SystemMonitorService.cpu.load_1 || 0}`;
                            if (modelData.id === "swap") return `${((SystemMonitorService.swap.used_mb || 0) / 1024).toFixed(1)} GB / ${((SystemMonitorService.swap.total_mb || 0) / 1024).toFixed(0)} GB`;
                            if (modelData.id === "net") return `${SystemMonitorService.net.iface || "--"} • ↑ ${SystemMonitorService.net.up_str || "0 B/s"}`;
                            if (modelData.id === "gpu0") return `${SystemStats.gpu0Mhz || 0} MHz • CPU ${SystemStats.cpuTemp || 0}°C`;
                            return `${((SystemMonitorService.ram.used_mb || 0) / 1024).toFixed(1)} GB / ${((SystemMonitorService.ram.total_mb || 0) / 1024).toFixed(1)} GB`;
                        }

                        // Exact same non-wrapping vertical curved-arc math as Omnibar
                        readonly property real angleRad: Math.max(-1.25, Math.min(1.25, diff * 0.36))
                        readonly property real arcRadius: 200
                        readonly property real cardW: isSelected ? 344 : 310
                        readonly property real cardH: isSelected ? 68 : 56
                        readonly property real centerY: (topArcViewport.height - cardH) / 2

                        width: cardW
                        height: cardH
                        x: 10 + (Math.cos(angleRad) * arcRadius - (arcRadius - 54))
                        y: centerY + diff * 66
                        z: 20 - absDiff
                        scale: isSelected ? 1.0 : 0.90
                        opacity: isSelected ? 1.0 : 0.65

                        Behavior on x { NumberAnimation { duration: 190; easing.type: Easing.OutCubic } }
                        Behavior on y { NumberAnimation { duration: 190; easing.type: Easing.OutCubic } }
                        Behavior on scale { NumberAnimation { duration: 190; easing.type: Easing.OutCubic } }
                        Behavior on opacity { NumberAnimation { duration: 150 } }

                        Rectangle {
                            anchors.centerIn: parent
                            width: parent.width + 10
                            height: parent.height + 10
                            radius: 22
                            visible: metricArcItem.isSelected
                            color: modelData.accent
                            opacity: monitorWindow.rightMode === "metric" ? 0.18 : 0.08
                        }

                        Rectangle {
                            anchors.fill: parent
                            radius: 17
                            color: metricArcItem.isSelected
                                ? Qt.rgba(Theme.bgModal.r, Theme.bgModal.g, Theme.bgModal.b, 0.92)
                                : Qt.rgba(Theme.bgCard.r, Theme.bgCard.g, Theme.bgCard.b, 0.72)
                            border.color: metricArcItem.isSelected ? modelData.accent : Theme.borderDim
                            border.width: metricArcItem.isSelected ? 1.8 : 1

                            RowLayout {
                                anchors.fill: parent
                                anchors.leftMargin: 14
                                anchors.rightMargin: 14
                                spacing: 12

                                Rectangle {
                                    width: metricArcItem.isSelected ? 38 : 32
                                    height: metricArcItem.isSelected ? 38 : 32
                                    radius: 10
                                    color: Qt.rgba(modelData.accent.r, modelData.accent.g, modelData.accent.b, 0.14)
                                    border.color: Qt.rgba(modelData.accent.r, modelData.accent.g, modelData.accent.b, 0.35)
                                    border.width: 1

                                    Icon {
                                        anchors.centerIn: parent
                                        name: modelData.icon
                                        size: metricArcItem.isSelected ? 18 : 15
                                        color: modelData.accent
                                    }
                                }

                                ColumnLayout {
                                    Layout.fillWidth: true
                                    spacing: 1
                                    Text {
                                        text: modelData.title
                                        font.family: Theme.fontFamily
                                        font.pixelSize: metricArcItem.isSelected ? 14 : 12
                                        font.bold: true
                                        color: Theme.textPrimary
                                    }
                                    Text {
                                        text: metricArcItem.metricSubText
                                        font.family: Theme.fontMono
                                        font.pixelSize: 10
                                        color: Theme.textMuted
                                    }
                                }

                                Text {
                                    text: metricArcItem.metricValText
                                    font.family: Theme.fontMono
                                    font.pixelSize: metricArcItem.isSelected ? 16 : 13
                                    font.bold: true
                                    color: modelData.accent
                                }
                            }

                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: monitorWindow.selectMetric(metricArcItem.index)
                            }
                        }
                    }
                }
            }

            // BOTTOM: Individual Floating Process Cards (Non-Arc List)
            ListView {
                id: processList
                Layout.fillWidth: true
                Layout.fillHeight: true
                spacing: 7
                clip: true
                boundsBehavior: Flickable.StopAtBounds
                model: monitorWindow.filteredItems

                ScrollBar.vertical: ScrollBar {
                    active: processList.moving || processList.flicking
                    policy: ScrollBar.AsNeeded
                }

                delegate: Rectangle {
                    id: procCard
                    required property var modelData
                    required property int index

                    readonly property bool isSelected: monitorWindow.rightMode === "process" && index === monitorWindow.selectedProcessIndex

                    width: processList.width - 8
                    height: 54
                    radius: 14
                    color: isSelected
                        ? Qt.rgba(Theme.bgModal.r, Theme.bgModal.g, Theme.bgModal.b, 0.94)
                        : (cardHover.containsMouse ? Qt.rgba(Theme.bgHover.r, Theme.bgHover.g, Theme.bgHover.b, 0.85) : Qt.rgba(Theme.bgCard.r, Theme.bgCard.g, Theme.bgCard.b, 0.72))
                    border.color: isSelected ? monitorWindow.activeMetric.accent : Theme.borderDim
                    border.width: isSelected ? 1.6 : 1

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 12
                        anchors.rightMargin: 12
                        spacing: 10

                        Rectangle {
                            width: 30
                            height: 30
                            radius: 8
                            color: Theme.bgSurface
                            border.color: Theme.borderDim
                            border.width: 1

                            Icon {
                                anchors.centerIn: parent
                                name: modelData.icon || "activity"
                                size: 14
                                color: procCard.isSelected ? monitorWindow.activeMetric.accent : Theme.textSecondary
                            }
                        }

                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 1

                            RowLayout {
                                Layout.fillWidth: true
                                spacing: 6

                                Text {
                                    text: modelData.name || "Unknown"
                                    font.family: Theme.fontFamily
                                    font.pixelSize: 12
                                    font.bold: true
                                    color: Theme.textPrimary
                                    elide: Text.ElideRight
                                    Layout.maximumWidth: 205
                                }

                                Text {
                                    text: `${modelData.pid || ""}`
                                    font.family: Theme.fontMono
                                    font.pixelSize: 10
                                    color: Theme.textMuted
                                }
                            }

                            Text {
                                Layout.fillWidth: true
                                text: modelData.command || modelData.category || ""
                                font.family: Theme.fontMono
                                font.pixelSize: 10
                                color: Theme.textMuted
                                elide: Text.ElideRight
                            }
                        }

                        ColumnLayout {
                            Layout.alignment: Qt.AlignVCenter | Qt.AlignRight
                            spacing: 1

                            Text {
                                Layout.alignment: Qt.AlignRight
                                text: monitorWindow.activeTab === "cpu"
                                    ? `${(modelData.cpu || 0).toFixed(1)}%`
                                    : (monitorWindow.activeTab === "swap"
                                        ? `${(modelData.swap_mb || 0).toFixed(0)} MB`
                                        : `${(modelData.rss_mb || 0).toFixed(0)} MB`)
                                font.family: Theme.fontMono
                                font.pixelSize: 12
                                font.bold: true
                                color: monitorWindow.activeMetric.accent
                            }

                            Text {
                                Layout.alignment: Qt.AlignRight
                                text: monitorWindow.activeTab === "cpu"
                                    ? `${(modelData.rss_mb || 0).toFixed(0)} MB`
                                    : `${(modelData.cpu || 0).toFixed(1)}% CPU`
                                font.family: Theme.fontMono
                                font.pixelSize: 10
                                color: Theme.textMuted
                            }
                        }
                    }

                    MouseArea {
                        id: cardHover
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: monitorWindow.selectProcess(procCard.index)
                    }
                }
            }
        }

        // ── RIGHT FLOATING LIQUID GLASS STAGE (Matches Omnibar's right card) ──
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
                accentColor: monitorWindow.activeMetric.accent
                showShadow: true
            }

            MouseArea { anchors.fill: parent }

            // ── MODE 1: LIVE METRIC GRAPH (CPU / RAM / SWAP) ─────────────────
            ColumnLayout {
                anchors.fill: parent
                anchors.margins: 24
                spacing: 16
                visible: monitorWindow.rightMode === "metric" || monitorWindow.selectedProcess === null

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 12

                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 3

                        Text {
                            text: `${monitorWindow.activeMetric.title} • Live Graph`
                            font.family: Theme.fontFamily
                            font.pixelSize: 19
                            font.bold: true
                            color: Theme.textPrimary
                        }

                        Text {
                            text: monitorWindow.activeTab === "cpu"
                                ? `${SystemMonitorService.cpu.cores} cores • Load 1m: ${SystemMonitorService.cpu.load_1}, 5m: ${SystemMonitorService.cpu.load_5}, 15m: ${SystemMonitorService.cpu.load_15}`
                                : (monitorWindow.activeTab === "swap"
                                    ? `${((SystemMonitorService.swap.used_mb || 0) / 1024).toFixed(2)} GB used • ${((SystemMonitorService.swap.free_mb || 0) / 1024).toFixed(2)} GB free`
                                    : (monitorWindow.activeTab === "net"
                                        ? `${SystemMonitorService.net.iface || "--"} • IP ${SystemMonitorService.net.ip || "--"} • ↑ ${SystemMonitorService.net.up_str || "0 B/s"}`
                                        : (monitorWindow.activeTab === "gpu0"
                                            ? `Primary GPU (GPU0) • ${SystemStats.gpu0Mhz || 0} MHz • CPU Temp ${SystemStats.cpuTemp || 0}°C`
                                            : `${((SystemMonitorService.ram.used_mb || 0) / 1024).toFixed(2)} GB used • ${((SystemMonitorService.ram.cached_mb || 0) / 1024).toFixed(2)} GB cached • ${((SystemMonitorService.ram.avail_mb || 0) / 1024).toFixed(2)} GB avail`)))
                            font.family: Theme.fontMono
                            font.pixelSize: 11
                            color: Theme.textMuted
                        }
                    }

                    Text {
                        text: monitorWindow.activeTab === "cpu"
                            ? `${(SystemMonitorService.cpu.percent || 0).toFixed(1)}%`
                            : (monitorWindow.activeTab === "swap"
                                ? `${SystemMonitorService.swap.used_percent || 0}%`
                                : (monitorWindow.activeTab === "net"
                                    ? (SystemMonitorService.net.down_str || "0 B/s")
                                    : (monitorWindow.activeTab === "gpu0"
                                        ? (SystemStats.gpu0Percent >= 0 ? `${SystemStats.gpu0Percent}%` : "N/A")
                                        : `${SystemMonitorService.ram.used_percent || 0}%`)))
                        font.family: Theme.fontMono
                        font.pixelSize: monitorWindow.activeTab === "net" ? 24 : 32
                        font.bold: true
                        color: monitorWindow.activeMetric.accent
                    }
                }

                Rectangle {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    radius: 18
                    color: Qt.rgba(0, 0, 0, 0.28)
                    border.color: Theme.borderDim
                    border.width: 1
                    clip: true

                    TelemetryGraphCanvas {
                        anchors.fill: parent
                        anchors.margins: 14
                        strokeColor: monitorWindow.activeMetric.accent
                        values: monitorWindow.activeTab === "cpu"
                            ? SystemMonitorService.cpuHistory
                            : (monitorWindow.activeTab === "swap"
                                ? SystemMonitorService.swapHistory
                                : (monitorWindow.activeTab === "net"
                                    ? SystemMonitorService.netHistory
                                    : (monitorWindow.activeTab === "gpu0" ? SystemMonitorService.gpu0History : SystemMonitorService.ramHistory)))
                    }
                }

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 12

                    Rectangle {
                        Layout.fillWidth: true; height: 70; radius: 14
                        color: Qt.rgba(1, 1, 1, 0.04); border.color: Theme.borderDim; border.width: 1
                        ColumnLayout {
                            anchors.centerIn: parent; spacing: 3
                            Text {
                                Layout.alignment: Qt.AlignHCenter
                                text: monitorWindow.activeTab === "cpu" ? "LOAD 1M" : (monitorWindow.activeTab === "swap" ? "SWAP USED" : (monitorWindow.activeTab === "net" ? "DOWNLOAD" : (monitorWindow.activeTab === "gpu0" ? "GPU0 FREQ" : "ACTIVE RAM")))
                                font.family: Theme.fontMono; font.pixelSize: 10; color: Theme.textMuted
                            }
                            Text {
                                Layout.alignment: Qt.AlignHCenter
                                text: monitorWindow.activeTab === "cpu"
                                    ? `${SystemMonitorService.cpu.load_1}`
                                    : (monitorWindow.activeTab === "swap"
                                        ? `${((SystemMonitorService.swap.used_mb || 0) / 1024).toFixed(2)} GB`
                                        : (monitorWindow.activeTab === "net"
                                            ? (SystemMonitorService.net.down_str || "0 B/s")
                                            : (monitorWindow.activeTab === "gpu0"
                                                ? `${SystemStats.gpu0Mhz || 0} MHz`
                                                : `${((SystemMonitorService.ram.used_mb || 0) / 1024).toFixed(2)} GB`)))
                                font.family: Theme.fontMono; font.pixelSize: 15; font.bold: true; color: Theme.textPrimary
                            }
                        }
                    }

                    Rectangle {
                        Layout.fillWidth: true; height: 70; radius: 14
                        color: Qt.rgba(1, 1, 1, 0.04); border.color: Theme.borderDim; border.width: 1
                        ColumnLayout {
                            anchors.centerIn: parent; spacing: 3
                            Text {
                                Layout.alignment: Qt.AlignHCenter
                                text: monitorWindow.activeTab === "cpu" ? "LOAD 5M" : (monitorWindow.activeTab === "swap" ? "SWAP FREE" : (monitorWindow.activeTab === "net" ? "UPLOAD" : (monitorWindow.activeTab === "gpu0" ? "CPU TEMP" : "CACHED")))
                                font.family: Theme.fontMono; font.pixelSize: 10; color: Theme.textMuted
                            }
                            Text {
                                Layout.alignment: Qt.AlignHCenter
                                text: monitorWindow.activeTab === "cpu"
                                    ? `${SystemMonitorService.cpu.load_5}`
                                    : (monitorWindow.activeTab === "swap"
                                        ? `${((SystemMonitorService.swap.free_mb || 0) / 1024).toFixed(2)} GB`
                                        : (monitorWindow.activeTab === "net"
                                            ? (SystemMonitorService.net.up_str || "0 B/s")
                                            : (monitorWindow.activeTab === "gpu0"
                                                ? `${SystemStats.cpuTemp || 0}°C`
                                                : `${((SystemMonitorService.ram.cached_mb || 0) / 1024).toFixed(2)} GB`)))
                                font.family: Theme.fontMono; font.pixelSize: 15; font.bold: true; color: Theme.textPrimary
                            }
                        }
                    }

                    Rectangle {
                        Layout.fillWidth: true; height: 70; radius: 14
                        color: Qt.rgba(1, 1, 1, 0.04); border.color: Theme.borderDim; border.width: 1
                        ColumnLayout {
                            anchors.centerIn: parent; spacing: 3
                            Text {
                                Layout.alignment: Qt.AlignHCenter
                                text: monitorWindow.activeTab === "cpu" ? "CORES" : (monitorWindow.activeTab === "swap" ? "PRESSURE" : (monitorWindow.activeTab === "net" ? "TOTAL RX / TX" : (monitorWindow.activeTab === "gpu0" ? "STATUS" : "AVAILABLE")))
                                font.family: Theme.fontMono; font.pixelSize: 10; color: Theme.textMuted
                            }
                            Text {
                                Layout.alignment: Qt.AlignHCenter
                                text: monitorWindow.activeTab === "cpu"
                                    ? `${SystemMonitorService.cpu.cores}`
                                    : (monitorWindow.activeTab === "swap"
                                        ? ((SystemMonitorService.swap.used_percent || 0) > 60 ? "HIGH" : "NORMAL")
                                        : (monitorWindow.activeTab === "net"
                                            ? `${SystemMonitorService.net.rx_total || "0 MB"} / ${SystemMonitorService.net.tx_total || "0 MB"}`
                                            : (monitorWindow.activeTab === "gpu0"
                                                ? (SystemStats.gpu0Percent >= 0 ? "ACTIVE" : "UNAVAILABLE")
                                                : `${((SystemMonitorService.ram.avail_mb || 0) / 1024).toFixed(2)} GB`)))
                                font.family: Theme.fontMono; font.pixelSize: 15; font.bold: true
                                color: monitorWindow.activeTab === "swap" && (SystemMonitorService.swap.used_percent || 0) > 60 ? Theme.accentRose : Theme.accentEmerald
                            }
                        }
                    }
                }

                Text {
                    Layout.alignment: Qt.AlignHCenter
                    text: "↑↓ / Click Process for Full Details   •   ←→ / Wheel Switch Metric   •   Esc Close"
                    font.family: Theme.fontMono
                    font.pixelSize: 10
                    color: Theme.textMuted
                }
            }

            // ── MODE 2: FULL PROCESS DETAILS (/proc + ps + Gauges + Actions) ─
            ColumnLayout {
                anchors.fill: parent
                anchors.margins: 24
                spacing: 14
                visible: monitorWindow.rightMode === "process" && monitorWindow.selectedProcess !== null

                // Top Row: Back to Graph + Name + User + PID
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 12

                    Rectangle {
                        width: 44
                        height: 44
                        radius: 12
                        color: Qt.rgba(monitorWindow.activeMetric.accent.r, monitorWindow.activeMetric.accent.g, monitorWindow.activeMetric.accent.b, 0.14)
                        border.color: Qt.rgba(monitorWindow.activeMetric.accent.r, monitorWindow.activeMetric.accent.g, monitorWindow.activeMetric.accent.b, 0.35)
                        border.width: 1

                        Icon {
                            anchors.centerIn: parent
                            name: (monitorWindow.selectedProcess && monitorWindow.selectedProcess.icon) || "activity"
                            size: 20
                            color: monitorWindow.activeMetric.accent
                        }
                    }

                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 2

                        Text {
                            Layout.fillWidth: true
                            text: monitorWindow.selectedProcess ? (monitorWindow.selectedProcess.name || "Unknown") : ""
                            font.family: Theme.fontFamily
                            font.pixelSize: 18
                            font.bold: true
                            color: Theme.textPrimary
                            elide: Text.ElideRight
                        }

                        Text {
                            text: `${(monitorWindow.selectedProcess && monitorWindow.selectedProcess.category) || "Process"} • User: ${(monitorWindow.selectedProcess && monitorWindow.selectedProcess.user) || SystemMonitorService.inspectedProcess.user || "—"}`
                            font.family: Theme.fontMono
                            font.pixelSize: 11
                            color: Theme.textMuted
                        }
                    }

                    Rectangle {
                        height: 28
                        radius: 14
                        implicitWidth: backRow.implicitWidth + 16
                        color: backMouse.containsMouse ? Qt.rgba(monitorWindow.activeMetric.accent.r, monitorWindow.activeMetric.accent.g, monitorWindow.activeMetric.accent.b, 0.22) : Qt.rgba(1, 1, 1, 0.06)
                        border.color: monitorWindow.activeMetric.accent
                        border.width: 1

                        RowLayout {
                            id: backRow
                            anchors.centerIn: parent
                            spacing: 6
                            Icon { name: "chevron-left"; size: 12; color: monitorWindow.activeMetric.accent }
                            Text {
                                text: `${monitorWindow.activeMetric.label} Graph`
                                font.family: Theme.fontMono
                                font.pixelSize: 11
                                font.bold: true
                                color: monitorWindow.activeMetric.accent
                            }
                        }

                        MouseArea {
                            id: backMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                monitorWindow.rightMode = "metric";
                                monitorWindow.selectedProcessIndex = -1;
                                monitorWindow.confirmKillPid = "";
                            }
                        }
                    }
                }

                // Live Kernel Metadata Grid (PID, PPID, State, Threads, Nice, Uptime)
                GridLayout {
                    Layout.fillWidth: true
                    columns: 6
                    columnSpacing: 8
                    rowSpacing: 8

                    Repeater {
                        model: [
                            { k: "PID",     v: monitorWindow.selectedProcess ? String(monitorWindow.selectedProcess.pid || "—") : "—" },
                            { k: "PPID",    v: String(SystemMonitorService.inspectedProcess.ppid || "—") },
                            { k: "STATE",   v: String(SystemMonitorService.inspectedProcess.state || "—") },
                            { k: "THREADS", v: String(SystemMonitorService.inspectedProcess.threads || "—") },
                            { k: "NICE",    v: String(SystemMonitorService.inspectedProcess.nice || "—") },
                            { k: "UPTIME",  v: String(SystemMonitorService.inspectedProcess.etime || "—") }
                        ]
                        delegate: Rectangle {
                            required property var modelData
                            Layout.fillWidth: true
                            height: 46
                            radius: 10
                            color: Qt.rgba(1, 1, 1, 0.04)
                            border.color: Theme.borderDim
                            border.width: 1

                            ColumnLayout {
                                anchors.centerIn: parent
                                spacing: 2
                                Text { Layout.alignment: Qt.AlignHCenter; text: modelData.k; font.family: Theme.fontMono; font.pixelSize: 9; color: Theme.textMuted }
                                Text { Layout.alignment: Qt.AlignHCenter; text: modelData.v; font.family: Theme.fontMono; font.pixelSize: 11; font.bold: true; color: Theme.textPrimary }
                            }
                        }
                    }
                }

                // Resource Gauges (CPU, RAM RSS + VSZ, Swap)
                Rectangle {
                    Layout.fillWidth: true
                    radius: 14
                    color: Qt.rgba(1, 1, 1, 0.04)
                    border.color: Theme.borderDim
                    border.width: 1
                    implicitHeight: gCol.implicitHeight + 24

                    ColumnLayout {
                        id: gCol
                        anchors.fill: parent
                        anchors.margins: 12
                        spacing: 9

                        // CPU
                        ColumnLayout {
                            Layout.fillWidth: true; spacing: 3
                            RowLayout {
                                Layout.fillWidth: true
                                Text { text: "CPU"; font.family: Theme.fontMono; font.pixelSize: 10; color: Theme.textMuted }
                                Item { Layout.fillWidth: true }
                                Text {
                                    text: `${monitorWindow.selectedProcess ? (monitorWindow.selectedProcess.cpu || 0).toFixed(1) : "0.0"}%`
                                    font.family: Theme.fontMono; font.pixelSize: 11; font.bold: true; color: Theme.accentEmerald
                                }
                            }
                            Rectangle {
                                Layout.fillWidth: true; height: 6; radius: 3; color: Theme.bgSurface
                                Rectangle {
                                    height: parent.height; radius: 3
                                    width: parent.width * Math.max(0, Math.min(1, (monitorWindow.selectedProcess ? (monitorWindow.selectedProcess.cpu || 0) : 0) / 100))
                                    color: Theme.accentEmerald
                                }
                            }
                        }

                        // RAM
                        ColumnLayout {
                            Layout.fillWidth: true; spacing: 3
                            RowLayout {
                                Layout.fillWidth: true
                                Text { text: "RAM (RSS / VSZ)"; font.family: Theme.fontMono; font.pixelSize: 10; color: Theme.textMuted }
                                Item { Layout.fillWidth: true }
                                Text {
                                    text: `${monitorWindow.selectedProcess ? (monitorWindow.selectedProcess.rss_mb || 0).toFixed(1) : "0.0"} MB  (${SystemMonitorService.inspectedProcess.vsz_mb || "—"} MB virt)`
                                    font.family: Theme.fontMono; font.pixelSize: 11; font.bold: true; color: Theme.accentSky
                                }
                            }
                            Rectangle {
                                Layout.fillWidth: true; height: 6; radius: 3; color: Theme.bgSurface
                                Rectangle {
                                    height: parent.height; radius: 3
                                    width: parent.width * Math.max(0, Math.min(1, (monitorWindow.selectedProcess ? (monitorWindow.selectedProcess.rss_mb || 0) : 0) / Math.max(1, SystemMonitorService.ram.total_mb || 4000)))
                                    color: Theme.accentSky
                                }
                            }
                        }

                        // SWAP
                        ColumnLayout {
                            Layout.fillWidth: true; spacing: 3
                            RowLayout {
                                Layout.fillWidth: true
                                Text { text: "SWAP"; font.family: Theme.fontMono; font.pixelSize: 10; color: Theme.textMuted }
                                Item { Layout.fillWidth: true }
                                Text {
                                    text: `${monitorWindow.selectedProcess ? (monitorWindow.selectedProcess.swap_mb || 0).toFixed(1) : "0.0"} MB`
                                    font.family: Theme.fontMono; font.pixelSize: 11; font.bold: true; color: Theme.accentAmber
                                }
                            }
                            Rectangle {
                                Layout.fillWidth: true; height: 6; radius: 3; color: Theme.bgSurface
                                Rectangle {
                                    height: parent.height; radius: 3
                                    width: parent.width * Math.max(0, Math.min(1, (monitorWindow.selectedProcess ? (monitorWindow.selectedProcess.swap_mb || 0) : 0) / Math.max(1, SystemMonitorService.swap.used_mb || 2000)))
                                    color: Theme.accentAmber
                                }
                            }
                        }
                    }
                }

                // Executable, Working Dir & Full Command
                Rectangle {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    radius: 14
                    color: Qt.rgba(1, 1, 1, 0.04)
                    border.color: Theme.borderDim
                    border.width: 1

                    ColumnLayout {
                        anchors.fill: parent
                        anchors.margins: 12
                        spacing: 6

                        RowLayout {
                            Layout.fillWidth: true
                            Text { text: "EXECUTABLE / CWD / COMMAND"; font.family: Theme.fontMono; font.pixelSize: 10; font.bold: true; color: Theme.textMuted }
                            Item { Layout.fillWidth: true }
                            Text {
                                text: monitorWindow.copyFeedback || "Click to copy command"
                                font.family: Theme.fontMono
                                font.pixelSize: 10
                                color: monitorWindow.copyFeedback ? Theme.accentEmerald : Theme.textMuted
                            }
                        }

                        Text {
                            Layout.fillWidth: true
                            text: `EXE: ${SystemMonitorService.inspectedProcess.exe || "—"}`
                            font.family: Theme.fontMono
                            font.pixelSize: 10
                            color: Theme.textSecondary
                            elide: Text.ElideMiddle
                        }

                        Text {
                            Layout.fillWidth: true
                            text: `CWD: ${SystemMonitorService.inspectedProcess.cwd || "—"}`
                            font.family: Theme.fontMono
                            font.pixelSize: 10
                            color: Theme.textSecondary
                            elide: Text.ElideMiddle
                        }

                        Text {
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            text: `CMD: ${(monitorWindow.selectedProcess && monitorWindow.selectedProcess.command) || "—"}`
                            font.family: Theme.fontMono
                            font.pixelSize: 10
                            color: Theme.textPrimary
                            wrapMode: Text.WrapAnywhere
                            elide: Text.ElideRight
                        }
                    }

                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            if (monitorWindow.selectedProcess && monitorWindow.selectedProcess.command) {
                                Quickshell.clipboardText = monitorWindow.selectedProcess.command;
                                monitorWindow.flashCopied("Copied!");
                            }
                        }
                    }
                }

                // Process Control Actions
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 10

                    Rectangle {
                        Layout.fillWidth: true
                        height: 36
                        radius: 10
                        color: termMouse.containsMouse ? Qt.rgba(Theme.accentAmber.r, Theme.accentAmber.g, Theme.accentAmber.b, 0.22) : Qt.rgba(1, 1, 1, 0.04)
                        border.color: Theme.accentAmber
                        border.width: 1

                        Text {
                            anchors.centerIn: parent
                            text: "Terminate (SIGTERM)"
                            font.family: Theme.fontFamily
                            font.pixelSize: 12
                            font.bold: true
                            color: Theme.accentAmber
                        }

                        MouseArea {
                            id: termMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                if (monitorWindow.selectedProcess && monitorWindow.selectedProcess.pid) {
                                    SystemMonitorService.killProcess(monitorWindow.selectedProcess.pid, false);
                                    monitorWindow.confirmKillPid = "";
                                }
                            }
                        }
                    }

                    Rectangle {
                        Layout.fillWidth: true
                        height: 36
                        radius: 10
                        readonly property bool confirming: monitorWindow.selectedProcess && monitorWindow.confirmKillPid === String(monitorWindow.selectedProcess.pid)
                        color: confirming ? Theme.accentRose : (killMouse.containsMouse ? Qt.rgba(Theme.accentRose.r, Theme.accentRose.g, Theme.accentRose.b, 0.20) : Qt.rgba(1, 1, 1, 0.04))
                        border.color: Theme.accentRose
                        border.width: 1

                        Text {
                            anchors.centerIn: parent
                            text: parent.confirming ? "Click Again to Confirm!" : "Force Kill (SIGKILL)"
                            font.family: Theme.fontFamily
                            font.pixelSize: 12
                            font.bold: true
                            color: parent.confirming ? "#FFFFFF" : Theme.accentRose
                        }

                        MouseArea {
                            id: killMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                if (!monitorWindow.selectedProcess || !monitorWindow.selectedProcess.pid) return;
                                const pidStr = String(monitorWindow.selectedProcess.pid);
                                if (monitorWindow.confirmKillPid === pidStr) {
                                    SystemMonitorService.killProcess(monitorWindow.selectedProcess.pid, true);
                                    monitorWindow.confirmKillPid = "";
                                } else {
                                    monitorWindow.confirmKillPid = pidStr;
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
