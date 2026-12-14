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

    property string activeTab: "ram" // "ram", "cpu", "swap", "groups"
    property int selectedIndex: 0
    property string confirmKillPid: ""
    property string copyFeedback: ""

    readonly property bool isGroupsTab: activeTab === "groups"

    readonly property var filteredItems: {
        const q = searchInput ? searchInput.text.toLowerCase().trim() : "";
        let rawList = [];

        if (activeTab === "groups") rawList = SystemMonitorService.groups || [];
        else if (activeTab === "cpu") rawList = SystemMonitorService.topByCpu || [];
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

    readonly property var selectedItem: {
        if (filteredItems.length === 0) return null;
        const idx = Math.max(0, Math.min(selectedIndex, filteredItems.length - 1));
        return filteredItems[idx];
    }

    function moveSelection(delta) {
        if (filteredItems.length === 0) return;
        selectedIndex = Math.max(0, Math.min(filteredItems.length - 1, selectedIndex + delta));
        confirmKillPid = "";
        processList.positionViewAtIndex(selectedIndex, ListView.Contain);
    }

    function flashCopied(label) {
        copyFeedback = label;
        copyFeedbackTimer.restart();
    }

    Timer {
        id: copyFeedbackTimer
        interval: 1800
        onTriggered: monitorWindow.copyFeedback = ""
    }

    onActiveTabChanged: {
        selectedIndex = 0;
        confirmKillPid = "";
    }

    onVisibleChanged: {
        if (visible) {
            confirmKillPid = "";
            copyFeedback = "";
            selectedIndex = 0;
            if (searchInput) searchInput.text = "";
            activeTab = ShellState.systemMonitorInitialTab || "ram";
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
                monitorWindow.activeTab = ShellState.systemMonitorInitialTab;
            }
        }
    }

    // Inline reusable live sparkline component
    component SparklineCanvas: Canvas {
        id: spark
        property var values: []
        property color strokeColor: Theme.accentSky

        onValuesChanged: requestPaint()
        onStrokeColorChanged: requestPaint()
        onWidthChanged: requestPaint()
        onHeightChanged: requestPaint()

        onPaint: {
            const ctx = getContext("2d");
            ctx.clearRect(0, 0, width, height);
            const pts = values || [];
            if (pts.length < 2 || width <= 4 || height <= 4) return;

            const n = pts.length;
            const padY = 4;
            const usableH = height - padY * 2;
            const stepX = width / Math.max(1, n - 1);

            ctx.beginPath();
            for (let i = 0; i < n; i++) {
                const v = Math.max(0, Math.min(100, Number(pts[i] || 0)));
                const px = i * stepX;
                const py = height - padY - (v / 100) * usableH;
                if (i === 0) ctx.moveTo(px, py);
                else ctx.lineTo(px, py);
            }

            ctx.lineWidth = 1.8;
            ctx.strokeStyle = strokeColor;
            ctx.lineJoin = "round";
            ctx.lineCap = "round";
            ctx.stroke();

            // Fill gradient under curve
            ctx.lineTo((n - 1) * stepX, height);
            ctx.lineTo(0, height);
            ctx.closePath();
            const grad = ctx.createLinearGradient(0, 0, 0, height);
            grad.addColorStop(0, Qt.rgba(strokeColor.r, strokeColor.g, strokeColor.b, 0.28));
            grad.addColorStop(1, Qt.rgba(strokeColor.r, strokeColor.g, strokeColor.b, 0.02));
            ctx.fillStyle = grad;
            ctx.fill();
        }
    }

    // Backdrop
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
            opacity: 0.48
        }
    }

    // Main Centered Liquid Glass Telemetry Studio
    Rectangle {
        id: menuCard
        width: Math.min(1020, monitorWindow.width - 48)
        height: Math.min(720, monitorWindow.height - 84)
        anchors.centerIn: parent
        radius: 26
        clip: true
        color: ShellState.glassEnabled ? "transparent" : Theme.bgModal
        border.color: ShellState.glassEnabled ? "transparent" : Theme.borderGlow
        border.width: ShellState.glassEnabled ? 0 : 1

        LiquidGlassSurface {
            radius: 26
            visible: ShellState.glassEnabled
            accentColor: Theme.accentSky
            showShadow: true
        }

        MouseArea {
            anchors.fill: parent
            onClicked: {
                if (monitorWindow.confirmKillPid !== "") {
                    monitorWindow.confirmKillPid = "";
                }
            }
        }

        ColumnLayout {
            anchors.fill: parent
            anchors.margins: 20
            spacing: 14

            // ── Header Row ───────────────────────────────────────────────────
            RowLayout {
                Layout.fillWidth: true
                spacing: 12

                Rectangle {
                    width: 38
                    height: 38
                    radius: 12
                    color: Qt.rgba(Theme.accentSky.r, Theme.accentSky.g, Theme.accentSky.b, 0.14)
                    border.color: Qt.rgba(Theme.accentSky.r, Theme.accentSky.g, Theme.accentSky.b, 0.35)
                    border.width: 1

                    Icon {
                        anchors.centerIn: parent
                        name: "activity"
                        size: 18
                        color: Theme.accentSky
                    }
                }

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 2

                    RowLayout {
                        spacing: 8
                        Text {
                            text: "System Telemetry"
                            font.family: Theme.fontFamily
                            font.pixelSize: 16
                            font.bold: true
                            color: Theme.textPrimary
                        }

                        Rectangle {
                            height: 20
                            radius: 10
                            implicitWidth: liveRow.implicitWidth + 14
                            color: Qt.rgba(Theme.accentEmerald.r, Theme.accentEmerald.g, Theme.accentEmerald.b, 0.14)
                            border.color: Qt.rgba(Theme.accentEmerald.r, Theme.accentEmerald.g, Theme.accentEmerald.b, 0.30)
                            border.width: 1

                            RowLayout {
                                id: liveRow
                                anchors.centerIn: parent
                                spacing: 5

                                Rectangle {
                                    width: 6
                                    height: 6
                                    radius: 3
                                    color: SystemMonitorService.loading ? Theme.accentAmber : Theme.accentEmerald
                                }

                                Text {
                                    text: `LIVE • ${SystemMonitorService.lastUpdated}`
                                    font.family: Theme.fontMono
                                    font.pixelSize: 10
                                    font.bold: true
                                    color: Theme.textSecondary
                                }
                            }
                        }

                        // Swap/Memory Pressure Warning Pill
                        Rectangle {
                            height: 20
                            radius: 10
                            visible: (SystemMonitorService.ram.used_percent || 0) >= 85 || (SystemMonitorService.swap.used_percent || 0) >= 60
                            implicitWidth: warnTxt.implicitWidth + 14
                            color: Qt.rgba(Theme.accentRose.r, Theme.accentRose.g, Theme.accentRose.b, 0.18)
                            border.color: Qt.rgba(Theme.accentRose.r, Theme.accentRose.g, Theme.accentRose.b, 0.45)
                            border.width: 1

                            Text {
                                id: warnTxt
                                anchors.centerIn: parent
                                text: "HIGH MEMORY PRESSURE"
                                font.family: Theme.fontMono
                                font.pixelSize: 10
                                font.bold: true
                                color: Theme.accentRose
                            }
                        }
                    }

                    Text {
                        text: `${SystemMonitorService.cpu.cores} Cores • ${(SystemMonitorService.ram.total_mb / 1024).toFixed(1)} GB RAM • Load ${SystemMonitorService.cpu.load_1} / ${SystemMonitorService.cpu.load_5} / ${SystemMonitorService.cpu.load_15}`
                        font.family: Theme.fontMono
                        font.pixelSize: 11
                        color: Theme.textMuted
                    }
                }

                // Launch btop in Kitty Button
                Rectangle {
                    height: 32
                    radius: 10
                    implicitWidth: btopBtnRow.implicitWidth + 18
                    color: btopMouse.containsMouse ? Qt.rgba(Theme.accentViolet.r, Theme.accentViolet.g, Theme.accentViolet.b, 0.22) : Theme.bgCard
                    border.color: btopMouse.containsMouse ? Theme.accentViolet : Theme.borderDim
                    border.width: 1

                    RowLayout {
                        id: btopBtnRow
                        anchors.centerIn: parent
                        spacing: 6

                        Icon {
                            name: "terminal"
                            size: 13
                            color: Theme.accentViolet
                        }

                        Text {
                            text: "btop"
                            font.family: Theme.fontMono
                            font.pixelSize: 11
                            font.bold: true
                            color: Theme.textPrimary
                        }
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

                // Refresh Button
                Rectangle {
                    width: 32
                    height: 32
                    radius: 10
                    color: refreshMouse.containsMouse ? Theme.bgHover : Theme.bgCard
                    border.color: Theme.borderDim
                    border.width: 1

                    Icon {
                        anchors.centerIn: parent
                        name: "refresh-cw"
                        size: 14
                        color: SystemMonitorService.loading ? Theme.accentAmber : Theme.textSecondary
                        rotation: SystemMonitorService.loading ? 360 : 0
                        Behavior on rotation { NumberAnimation { duration: 500 } }
                    }

                    MouseArea {
                        id: refreshMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: SystemMonitorService.refresh()
                    }
                }

                // Close Button
                Rectangle {
                    width: 32
                    height: 32
                    radius: 10
                    color: closeMouse.containsMouse ? Theme.bgHover : Theme.bgCard
                    border.color: Theme.borderDim
                    border.width: 1

                    Icon {
                        anchors.centerIn: parent
                        name: "x"
                        size: 14
                        color: closeMouse.containsMouse ? Theme.accentRose : Theme.textMuted
                    }

                    MouseArea {
                        id: closeMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: ShellState.systemMonitorOpen = false
                    }
                }
            }

            // ── Top Live Sparkline Telemetry Cards ───────────────────────────
            RowLayout {
                Layout.fillWidth: true
                spacing: 12

                // 1. RAM Sparkline Card
                Rectangle {
                    Layout.fillWidth: true
                    height: 106
                    radius: 16
                    color: monitorWindow.activeTab === "ram" ? Qt.rgba(Theme.accentSky.r, Theme.accentSky.g, Theme.accentSky.b, 0.10) : Theme.bgCard
                    border.color: monitorWindow.activeTab === "ram" ? Theme.accentSky : Theme.borderDim
                    border.width: monitorWindow.activeTab === "ram" ? 1.5 : 1
                    clip: true

                    SparklineCanvas {
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.bottom: parent.bottom
                        height: 46
                        values: SystemMonitorService.ramHistory
                        strokeColor: (SystemMonitorService.ram.used_percent || 0) > 85 ? Theme.accentRose : Theme.accentSky
                    }

                    ColumnLayout {
                        anchors.fill: parent
                        anchors.margins: 12
                        spacing: 4

                        RowLayout {
                            Layout.fillWidth: true
                            Text {
                                text: "MEMORY (RAM)"
                                font.family: Theme.fontMono
                                font.pixelSize: 10
                                font.bold: true
                                color: Theme.textMuted
                            }
                            Item { Layout.fillWidth: true }
                            Text {
                                text: `${SystemMonitorService.ram.used_percent || 0}%`
                                font.family: Theme.fontMono
                                font.pixelSize: 15
                                font.bold: true
                                color: (SystemMonitorService.ram.used_percent || 0) > 85 ? Theme.accentRose : ((SystemMonitorService.ram.used_percent || 0) > 70 ? Theme.accentAmber : Theme.accentSky)
                            }
                        }

                        Text {
                            text: `${((SystemMonitorService.ram.used_mb || 0) / 1024).toFixed(1)} GB used • ${((SystemMonitorService.ram.avail_mb || 0) / 1024).toFixed(1)} GB avail`
                            font.family: Theme.fontMono
                            font.pixelSize: 11
                            color: Theme.textPrimary
                        }

                        Item { Layout.fillHeight: true }
                    }

                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: monitorWindow.activeTab = "ram"
                    }
                }

                // 2. CPU Sparkline Card
                Rectangle {
                    Layout.fillWidth: true
                    height: 106
                    radius: 16
                    color: monitorWindow.activeTab === "cpu" ? Qt.rgba(Theme.accentEmerald.r, Theme.accentEmerald.g, Theme.accentEmerald.b, 0.10) : Theme.bgCard
                    border.color: monitorWindow.activeTab === "cpu" ? Theme.accentEmerald : Theme.borderDim
                    border.width: monitorWindow.activeTab === "cpu" ? 1.5 : 1
                    clip: true

                    SparklineCanvas {
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.bottom: parent.bottom
                        height: 46
                        values: SystemMonitorService.cpuHistory
                        strokeColor: (SystemMonitorService.cpu.percent || 0) > 80 ? Theme.accentRose : ((SystemMonitorService.cpu.percent || 0) > 50 ? Theme.accentAmber : Theme.accentEmerald)
                    }

                    ColumnLayout {
                        anchors.fill: parent
                        anchors.margins: 12
                        spacing: 4

                        RowLayout {
                            Layout.fillWidth: true
                            Text {
                                text: "CPU LOAD"
                                font.family: Theme.fontMono
                                font.pixelSize: 10
                                font.bold: true
                                color: Theme.textMuted
                            }
                            Item { Layout.fillWidth: true }
                            Text {
                                text: `${(SystemMonitorService.cpu.percent || 0).toFixed(1)}%`
                                font.family: Theme.fontMono
                                font.pixelSize: 15
                                font.bold: true
                                color: (SystemMonitorService.cpu.percent || 0) > 80 ? Theme.accentRose : ((SystemMonitorService.cpu.percent || 0) > 50 ? Theme.accentAmber : Theme.accentEmerald)
                            }
                        }

                        Text {
                            text: `1m: ${SystemMonitorService.cpu.load_1} • 5m: ${SystemMonitorService.cpu.load_5}`
                            font.family: Theme.fontMono
                            font.pixelSize: 11
                            color: Theme.textPrimary
                        }

                        Item { Layout.fillHeight: true }
                    }

                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: monitorWindow.activeTab = "cpu"
                    }
                }

                // 3. SWAP Sparkline Card
                Rectangle {
                    Layout.fillWidth: true
                    height: 106
                    radius: 16
                    color: monitorWindow.activeTab === "swap" ? Qt.rgba(Theme.accentAmber.r, Theme.accentAmber.g, Theme.accentAmber.b, 0.10) : Theme.bgCard
                    border.color: monitorWindow.activeTab === "swap" ? Theme.accentAmber : Theme.borderDim
                    border.width: monitorWindow.activeTab === "swap" ? 1.5 : 1
                    clip: true

                    SparklineCanvas {
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.bottom: parent.bottom
                        height: 46
                        values: SystemMonitorService.swapHistory
                        strokeColor: (SystemMonitorService.swap.used_percent || 0) > 60 ? Theme.accentRose : Theme.accentAmber
                    }

                    ColumnLayout {
                        anchors.fill: parent
                        anchors.margins: 12
                        spacing: 4

                        RowLayout {
                            Layout.fillWidth: true
                            Text {
                                text: "SWAP DISK"
                                font.family: Theme.fontMono
                                font.pixelSize: 10
                                font.bold: true
                                color: Theme.textMuted
                            }
                            Item { Layout.fillWidth: true }
                            Text {
                                text: `${SystemMonitorService.swap.used_percent || 0}%`
                                font.family: Theme.fontMono
                                font.pixelSize: 15
                                font.bold: true
                                color: (SystemMonitorService.swap.used_percent || 0) > 60 ? Theme.accentRose : ((SystemMonitorService.swap.used_percent || 0) > 25 ? Theme.accentAmber : Theme.textSecondary)
                            }
                        }

                        Text {
                            text: `${((SystemMonitorService.swap.used_mb || 0) / 1024).toFixed(1)} GB used • ${((SystemMonitorService.swap.free_mb || 0) / 1024).toFixed(1)} GB free`
                            font.family: Theme.fontMono
                            font.pixelSize: 11
                            color: Theme.textPrimary
                        }

                        Item { Layout.fillHeight: true }
                    }

                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: monitorWindow.activeTab = "swap"
                    }
                }
            }

            // ── Tabs + Filter Bar ────────────────────────────────────────────
            RowLayout {
                Layout.fillWidth: true
                spacing: 10

                Rectangle {
                    height: 36
                    radius: 12
                    color: Theme.bgCard
                    border.color: Theme.borderDim
                    border.width: 1
                    implicitWidth: tabPillRow.implicitWidth + 10

                    RowLayout {
                        id: tabPillRow
                        anchors.centerIn: parent
                        spacing: 4

                        Repeater {
                            model: [
                                { id: "ram", label: "RAM", accent: Theme.accentSky },
                                { id: "cpu", label: "CPU", accent: Theme.accentEmerald },
                                { id: "swap", label: "Swap", accent: Theme.accentAmber },
                                { id: "groups", label: "App Groups", accent: Theme.accentViolet }
                            ]

                            delegate: Rectangle {
                                required property var modelData
                                readonly property bool active: monitorWindow.activeTab === modelData.id
                                height: 28
                                radius: 9
                                implicitWidth: tabTxt.implicitWidth + 18
                                color: active ? Qt.rgba(modelData.accent.r, modelData.accent.g, modelData.accent.b, 0.18) : "transparent"
                                border.color: active ? Qt.rgba(modelData.accent.r, modelData.accent.g, modelData.accent.b, 0.45) : "transparent"
                                border.width: 1

                                Text {
                                    id: tabTxt
                                    anchors.centerIn: parent
                                    text: modelData.label
                                    font.family: Theme.fontFamily
                                    font.pixelSize: 11
                                    font.bold: active
                                    color: active ? modelData.accent : Theme.textMuted
                                }

                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: monitorWindow.activeTab = modelData.id
                                }
                            }
                        }
                    }
                }

                // Filter Search Box
                Rectangle {
                    Layout.fillWidth: true
                    height: 36
                    radius: 12
                    color: Theme.bgCard
                    border.color: searchInput.activeFocus ? Theme.accentSky : Theme.borderDim
                    border.width: 1

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 12
                        anchors.rightMargin: 10
                        spacing: 8

                        Icon {
                            name: "search"
                            size: 14
                            color: Theme.textMuted
                        }

                        TextInput {
                            id: searchInput
                            Layout.fillWidth: true
                            font.family: Theme.fontFamily
                            font.pixelSize: 12
                            color: Theme.textPrimary
                            clip: true
                            selectByMouse: true

                            onTextChanged: monitorWindow.selectedIndex = 0

                            Keys.onUpPressed: monitorWindow.moveSelection(-1)
                            Keys.onDownPressed: monitorWindow.moveSelection(1)
                            Keys.onEscapePressed: {
                                if (monitorWindow.confirmKillPid !== "") {
                                    monitorWindow.confirmKillPid = "";
                                } else if (text.length > 0) {
                                    text = "";
                                } else {
                                    ShellState.systemMonitorOpen = false;
                                }
                            }

                            Text {
                                text: "Filter processes, commands, or PIDs... (↑/↓ select)"
                                font.family: Theme.fontFamily
                                font.pixelSize: 12
                                color: Theme.textMuted
                                opacity: 0.6
                                visible: searchInput.text.length === 0
                            }
                        }

                        Icon {
                            name: "x"
                            size: 13
                            color: Theme.textMuted
                            visible: searchInput.text.length > 0
                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: searchInput.text = ""
                            }
                        }
                    }
                }
            }

            // ── Main Split View: Process List + Inspector ────────────────────
            RowLayout {
                Layout.fillWidth: true
                Layout.fillHeight: true
                spacing: 14

                // LEFT: Process / Group List
                Rectangle {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    radius: 16
                    color: Theme.bgCard
                    border.color: Theme.borderDim
                    border.width: 1
                    clip: true

                    ListView {
                        id: processList
                        anchors.fill: parent
                        anchors.margins: 8
                        spacing: 6
                        clip: true
                        boundsBehavior: Flickable.StopAtBounds
                        model: monitorWindow.filteredItems

                        ScrollBar.vertical: ScrollBar {
                            active: processList.moving || processList.flicking
                            policy: ScrollBar.AsNeeded
                        }

                        delegate: Rectangle {
                            id: procRow
                            required property var modelData
                            required property int index

                            readonly property bool isSelected: index === monitorWindow.selectedIndex
                            readonly property bool isGroup: monitorWindow.isGroupsTab
                            readonly property real primaryRatio: {
                                if (monitorWindow.activeTab === "cpu") return Math.max(0, Math.min(1, (modelData.cpu || 0) / 100));
                                if (monitorWindow.activeTab === "swap") return Math.max(0, Math.min(1, (modelData.swap_mb || 0) / Math.max(1, SystemMonitorService.swap.used_mb || 1000)));
                                return Math.max(0, Math.min(1, (modelData.rss_mb || 0) / Math.max(1, SystemMonitorService.ram.total_mb || 4000)));
                            }

                            width: processList.width
                            height: 56
                            radius: 12
                            color: isSelected
                                ? Qt.rgba(Theme.accentSky.r, Theme.accentSky.g, Theme.accentSky.b, 0.14)
                                : (rowHover.containsMouse ? Theme.bgHover : Qt.rgba(1, 1, 1, 0.02))
                            border.color: isSelected
                                ? Qt.rgba(Theme.accentSky.r, Theme.accentSky.g, Theme.accentSky.b, 0.55)
                                : Theme.borderDim
                            border.width: isSelected ? 1.5 : 1

                            // Bottom mini intensity bar
                            Rectangle {
                                anchors.left: parent.left
                                anchors.bottom: parent.bottom
                                anchors.leftMargin: 10
                                anchors.bottomMargin: 3
                                height: 2
                                radius: 1
                                width: Math.max(8, (parent.width - 20) * procRow.primaryRatio)
                                color: monitorWindow.activeTab === "cpu"
                                    ? ((modelData.cpu || 0) > 50 ? Theme.accentRose : Theme.accentEmerald)
                                    : (monitorWindow.activeTab === "swap" ? Theme.accentAmber : Theme.accentSky)
                                opacity: 0.75
                            }

                            RowLayout {
                                anchors.fill: parent
                                anchors.leftMargin: 12
                                anchors.rightMargin: 12
                                spacing: 10

                                Rectangle {
                                    width: 32
                                    height: 32
                                    radius: 9
                                    color: Theme.bgSurface
                                    border.color: Theme.borderDim
                                    border.width: 1

                                    Icon {
                                        anchors.centerIn: parent
                                        name: modelData.icon || "activity"
                                        size: 15
                                        color: procRow.isSelected ? Theme.accentSky : Theme.textSecondary
                                    }
                                }

                                ColumnLayout {
                                    Layout.fillWidth: true
                                    spacing: 2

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
                                            Layout.maximumWidth: 230
                                        }

                                        Rectangle {
                                            visible: !procRow.isGroup
                                            height: 16
                                            radius: 4
                                            implicitWidth: pidTag.implicitWidth + 8
                                            color: Theme.bgSurface

                                            Text {
                                                id: pidTag
                                                anchors.centerIn: parent
                                                text: `${modelData.pid || ""}`
                                                font.family: Theme.fontMono
                                                font.pixelSize: 9
                                                color: Theme.textMuted
                                            }
                                        }

                                        Rectangle {
                                            visible: procRow.isGroup
                                            height: 16
                                            radius: 4
                                            implicitWidth: cntTag.implicitWidth + 8
                                            color: Theme.bgSurface

                                            Text {
                                                id: cntTag
                                                anchors.centerIn: parent
                                                text: `${modelData.count || 0} procs`
                                                font.family: Theme.fontMono
                                                font.pixelSize: 9
                                                color: Theme.accentViolet
                                            }
                                        }
                                    }

                                    Text {
                                        Layout.fillWidth: true
                                        text: procRow.isGroup
                                            ? `${modelData.percent_ram || 0}% of total RAM`
                                            : (modelData.command || modelData.category || "")
                                        font.family: Theme.fontMono
                                        font.pixelSize: 10
                                        color: Theme.textMuted
                                        elide: Text.ElideRight
                                    }
                                }

                                ColumnLayout {
                                    Layout.alignment: Qt.AlignVCenter | Qt.AlignRight
                                    spacing: 2

                                    Text {
                                        Layout.alignment: Qt.AlignRight
                                        text: monitorWindow.activeTab === "cpu"
                                            ? `${(modelData.cpu || 0).toFixed(1)}% CPU`
                                            : (monitorWindow.activeTab === "swap"
                                                ? `${(modelData.swap_mb || 0).toFixed(0)} MB SWAP`
                                                : `${(modelData.rss_mb || 0).toFixed(0)} MB`)
                                        font.family: Theme.fontMono
                                        font.pixelSize: 12
                                        font.bold: true
                                        color: Theme.textPrimary
                                    }

                                    Text {
                                        Layout.alignment: Qt.AlignRight
                                        text: monitorWindow.activeTab === "cpu"
                                            ? `${(modelData.rss_mb || 0).toFixed(0)} MB RAM`
                                            : `${(modelData.cpu || 0).toFixed(1)}% CPU`
                                        font.family: Theme.fontMono
                                        font.pixelSize: 10
                                        color: Theme.textMuted
                                    }
                                }
                            }

                            MouseArea {
                                id: rowHover
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    monitorWindow.selectedIndex = procRow.index;
                                    monitorWindow.confirmKillPid = "";
                                }
                            }
                        }
                    }

                    Text {
                        anchors.centerIn: parent
                        visible: monitorWindow.filteredItems.length === 0
                        text: SystemMonitorService.loading ? "Scanning processes..." : "No matching processes"
                        font.family: Theme.fontFamily
                        font.pixelSize: 13
                        color: Theme.textMuted
                    }
                }

                // RIGHT: Live Process / Group Inspector Pane
                Rectangle {
                    Layout.preferredWidth: 330
                    Layout.fillHeight: true
                    radius: 16
                    color: Theme.bgCard
                    border.color: Theme.borderDim
                    border.width: 1

                    ColumnLayout {
                        anchors.fill: parent
                        anchors.margins: 16
                        spacing: 14
                        visible: monitorWindow.selectedItem !== null

                        // Selected Header
                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 12

                            Rectangle {
                                width: 42
                                height: 42
                                radius: 12
                                color: Qt.rgba(Theme.accentSky.r, Theme.accentSky.g, Theme.accentSky.b, 0.14)
                                border.color: Qt.rgba(Theme.accentSky.r, Theme.accentSky.g, Theme.accentSky.b, 0.35)
                                border.width: 1

                                Icon {
                                    anchors.centerIn: parent
                                    name: (monitorWindow.selectedItem && monitorWindow.selectedItem.icon) || "activity"
                                    size: 20
                                    color: Theme.accentSky
                                }
                            }

                            ColumnLayout {
                                Layout.fillWidth: true
                                spacing: 2

                                Text {
                                    Layout.fillWidth: true
                                    text: monitorWindow.selectedItem ? (monitorWindow.selectedItem.name || "Unknown") : ""
                                    font.family: Theme.fontFamily
                                    font.pixelSize: 15
                                    font.bold: true
                                    color: Theme.textPrimary
                                    elide: Text.ElideRight
                                }

                                Text {
                                    text: monitorWindow.isGroupsTab
                                        ? `Group • ${monitorWindow.selectedItem ? monitorWindow.selectedItem.count : 0} processes`
                                        : `PID ${monitorWindow.selectedItem ? monitorWindow.selectedItem.pid : ""} • ${(monitorWindow.selectedItem && monitorWindow.selectedItem.category) || "Process"}`
                                    font.family: Theme.fontMono
                                    font.pixelSize: 11
                                    color: Theme.textMuted
                                }
                            }
                        }

                        // Resource Gauges
                        Rectangle {
                            Layout.fillWidth: true
                            radius: 12
                            color: Theme.bgSurface
                            border.color: Theme.borderDim
                            border.width: 1
                            implicitHeight: gaugeCol.implicitHeight + 24

                            ColumnLayout {
                                id: gaugeCol
                                anchors.fill: parent
                                anchors.margins: 12
                                spacing: 10

                                // CPU Gauge
                                ColumnLayout {
                                    Layout.fillWidth: true
                                    spacing: 4
                                    RowLayout {
                                        Layout.fillWidth: true
                                        Text { text: "CPU"; font.family: Theme.fontMono; font.pixelSize: 10; color: Theme.textMuted }
                                        Item { Layout.fillWidth: true }
                                        Text {
                                            text: `${monitorWindow.selectedItem ? (monitorWindow.selectedItem.cpu || 0).toFixed(1) : "0.0"}%`
                                            font.family: Theme.fontMono; font.pixelSize: 11; font.bold: true
                                            color: Theme.accentEmerald
                                        }
                                    }
                                    Rectangle {
                                        Layout.fillWidth: true; height: 6; radius: 3; color: Theme.bgCard
                                        Rectangle {
                                            height: parent.height; radius: 3
                                            width: parent.width * Math.max(0, Math.min(1, (monitorWindow.selectedItem ? (monitorWindow.selectedItem.cpu || 0) : 0) / 100))
                                            color: Theme.accentEmerald
                                        }
                                    }
                                }

                                // RAM Gauge
                                ColumnLayout {
                                    Layout.fillWidth: true
                                    spacing: 4
                                    RowLayout {
                                        Layout.fillWidth: true
                                        Text { text: "RAM (RSS)"; font.family: Theme.fontMono; font.pixelSize: 10; color: Theme.textMuted }
                                        Item { Layout.fillWidth: true }
                                        Text {
                                            text: `${monitorWindow.selectedItem ? (monitorWindow.selectedItem.rss_mb || 0).toFixed(1) : "0.0"} MB`
                                            font.family: Theme.fontMono; font.pixelSize: 11; font.bold: true
                                            color: Theme.accentSky
                                        }
                                    }
                                    Rectangle {
                                        Layout.fillWidth: true; height: 6; radius: 3; color: Theme.bgCard
                                        Rectangle {
                                            height: parent.height; radius: 3
                                            width: parent.width * Math.max(0, Math.min(1, (monitorWindow.selectedItem ? (monitorWindow.selectedItem.rss_mb || 0) : 0) / Math.max(1, SystemMonitorService.ram.total_mb || 4000)))
                                            color: Theme.accentSky
                                        }
                                    }
                                }

                                // Swap Gauge
                                ColumnLayout {
                                    Layout.fillWidth: true
                                    spacing: 4
                                    RowLayout {
                                        Layout.fillWidth: true
                                        Text { text: "SWAP"; font.family: Theme.fontMono; font.pixelSize: 10; color: Theme.textMuted }
                                        Item { Layout.fillWidth: true }
                                        Text {
                                            text: `${monitorWindow.selectedItem ? (monitorWindow.selectedItem.swap_mb || 0).toFixed(1) : "0.0"} MB`
                                            font.family: Theme.fontMono; font.pixelSize: 11; font.bold: true
                                            color: Theme.accentAmber
                                        }
                                    }
                                    Rectangle {
                                        Layout.fillWidth: true; height: 6; radius: 3; color: Theme.bgCard
                                        Rectangle {
                                            height: parent.height; radius: 3
                                            width: parent.width * Math.max(0, Math.min(1, (monitorWindow.selectedItem ? (monitorWindow.selectedItem.swap_mb || 0) : 0) / Math.max(1, SystemMonitorService.swap.used_mb || 2000)))
                                            color: Theme.accentAmber
                                        }
                                    }
                                }
                            }
                        }

                        // Command Line Box
                        Rectangle {
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            visible: !monitorWindow.isGroupsTab
                            radius: 12
                            color: Theme.bgSurface
                            border.color: Theme.borderDim
                            border.width: 1

                            ColumnLayout {
                                anchors.fill: parent
                                anchors.margins: 12
                                spacing: 6

                                RowLayout {
                                    Layout.fillWidth: true
                                    Text {
                                        text: "COMMAND"
                                        font.family: Theme.fontMono
                                        font.pixelSize: 10
                                        font.bold: true
                                        color: Theme.textMuted
                                    }
                                    Item { Layout.fillWidth: true }
                                    Text {
                                        text: monitorWindow.copyFeedback || "Click to copy"
                                        font.family: Theme.fontMono
                                        font.pixelSize: 10
                                        color: monitorWindow.copyFeedback ? Theme.accentEmerald : Theme.textMuted
                                    }
                                }

                                Text {
                                    Layout.fillWidth: true
                                    Layout.fillHeight: true
                                    text: (monitorWindow.selectedItem && monitorWindow.selectedItem.command) || "No command metadata"
                                    font.family: Theme.fontMono
                                    font.pixelSize: 10
                                    color: Theme.textSecondary
                                    wrapMode: Text.WrapAnywhere
                                    elide: Text.ElideRight
                                }
                            }

                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    if (monitorWindow.selectedItem && monitorWindow.selectedItem.command) {
                                        Quickshell.clipboardText = monitorWindow.selectedItem.command;
                                        monitorWindow.flashCopied("Copied!");
                                    }
                                }
                            }
                        }

                        Item {
                            Layout.fillHeight: true
                            visible: monitorWindow.isGroupsTab
                        }

                        // Process Kill Actions
                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 8
                            visible: !monitorWindow.isGroupsTab && monitorWindow.selectedItem !== null

                            // Graceful SIGTERM
                            Rectangle {
                                Layout.fillWidth: true
                                height: 34
                                radius: 10
                                color: termMouse.containsMouse ? Qt.rgba(Theme.accentAmber.r, Theme.accentAmber.g, Theme.accentAmber.b, 0.22) : Theme.bgSurface
                                border.color: Theme.accentAmber
                                border.width: 1

                                Text {
                                    anchors.centerIn: parent
                                    text: "Terminate"
                                    font.family: Theme.fontFamily
                                    font.pixelSize: 11
                                    font.bold: true
                                    color: Theme.accentAmber
                                }

                                MouseArea {
                                    id: termMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        if (monitorWindow.selectedItem && monitorWindow.selectedItem.pid) {
                                            SystemMonitorService.killProcess(monitorWindow.selectedItem.pid, false);
                                            monitorWindow.confirmKillPid = "";
                                        }
                                    }
                                }
                            }

                            // 2-step Force Kill (SIGKILL)
                            Rectangle {
                                Layout.fillWidth: true
                                height: 34
                                radius: 10
                                readonly property bool confirming: monitorWindow.selectedItem && monitorWindow.confirmKillPid === String(monitorWindow.selectedItem.pid)
                                color: confirming ? Theme.accentRose : (killMouse.containsMouse ? Qt.rgba(Theme.accentRose.r, Theme.accentRose.g, Theme.accentRose.b, 0.20) : Theme.bgSurface)
                                border.color: Theme.accentRose
                                border.width: 1

                                Text {
                                    anchors.centerIn: parent
                                    text: parent.confirming ? "Confirm Kill!" : "Force Kill"
                                    font.family: Theme.fontFamily
                                    font.pixelSize: 11
                                    font.bold: true
                                    color: parent.confirming ? "#FFFFFF" : Theme.accentRose
                                }

                                MouseArea {
                                    id: killMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        if (!monitorWindow.selectedItem || !monitorWindow.selectedItem.pid) return;
                                        const pidStr = String(monitorWindow.selectedItem.pid);
                                        if (monitorWindow.confirmKillPid === pidStr) {
                                            SystemMonitorService.killProcess(monitorWindow.selectedItem.pid, true);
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

            // ── Footer Action Bar ────────────────────────────────────────────
            RowLayout {
                Layout.fillWidth: true
                spacing: 10

                Rectangle {
                    height: 30
                    radius: 8
                    implicitWidth: dropCacheRow.implicitWidth + 16
                    color: cacheMouse.containsMouse ? Theme.bgHover : Theme.bgCard
                    border.color: Theme.borderDim
                    border.width: 1

                    RowLayout {
                        id: dropCacheRow
                        anchors.centerIn: parent
                        spacing: 6

                        Icon {
                            name: "trash-2"
                            size: 12
                            color: Theme.accentAmber
                        }

                        Text {
                            text: "Drop Caches"
                            font.family: Theme.fontFamily
                            font.pixelSize: 11
                            color: Theme.textSecondary
                        }
                    }

                    MouseArea {
                        id: cacheMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: SystemMonitorService.dropCaches()
                    }
                }

                Item { Layout.fillWidth: true }

                Text {
                    text: "Ctrl+Shift+Esc opens btop in Kitty • ↑/↓ select • Esc close"
                    font.family: Theme.fontMono
                    font.pixelSize: 10
                    color: Theme.textMuted
                }
            }
        }
    }
}
