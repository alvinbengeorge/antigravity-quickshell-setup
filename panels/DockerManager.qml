import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import Quickshell
import Quickshell.Wayland
import "../theme"
import "../services"
import "../components"

PanelWindow {
    id: dockerWindow

    visible: ShellState.dockerOpen
    color: "transparent"

    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }

    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.namespace: "quickshell:docker"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: ShellState.dockerOpen ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

    property string activeTab: "all" // "all" | "running" | "stopped" | "images"
    property int selectedIndex: 0
    property int selectedLogLines: 100

    readonly property bool isImagesMode: activeTab === "images"

    readonly property var filteredItems: {
        const _d1 = DockerService.containers;
        const _d2 = DockerService.images;
        const q = searchInput.text.trim().toLowerCase();

        if (isImagesMode) {
            const imgs = DockerService.images || [];
            if (!q) return imgs;
            return imgs.filter(img => {
                const repo = (img.repository || "").toLowerCase();
                const tag = (img.tag || "").toLowerCase();
                const id = (img.id || "").toLowerCase();
                return repo.indexOf(q) !== -1 || tag.indexOf(q) !== -1 || id.indexOf(q) !== -1;
            });
        }

        const list = DockerService.containers || [];
        return list.filter(c => {
            if (activeTab === "running" && c.state !== "running") return false;
            if (activeTab === "stopped" && c.state === "running") return false;
            if (q) {
                const name = (c.name || "").toLowerCase();
                const image = (c.image || "").toLowerCase();
                const proj = (c.compose_project || "").toLowerCase();
                return name.indexOf(q) !== -1 || image.indexOf(q) !== -1 || proj.indexOf(q) !== -1;
            }
            return true;
        });
    }

    readonly property var selectedItem: {
        if (filteredItems.length > 0 && selectedIndex >= 0 && selectedIndex < filteredItems.length) {
            return filteredItems[selectedIndex];
        }
        return null;
    }

    onVisibleChanged: {
        if (visible) {
            searchInput.text = "";
            selectedIndex = 0;
            DockerService.refresh();
            DockerService.updateStats();
            Qt.callLater(() => searchInput.forceActiveFocus());
        }
    }

    onSelectedItemChanged: {
        if (visible && !isImagesMode && selectedItem && selectedItem.name) {
            if (DockerService.activeLogContainer !== selectedItem.name) {
                DockerService.fetchLogs(selectedItem.name, selectedLogLines);
            }
        }
    }

    function moveSelection(delta) {
        const len = filteredItems.length;
        if (len <= 0) return;
        selectedIndex = Math.max(0, Math.min(len - 1, selectedIndex + delta));
    }

    // Backdrop dimmer
    MouseArea {
        anchors.fill: parent
        onClicked: ShellState.dockerOpen = false
        Rectangle {
            anchors.fill: parent
            color: "#000000"
            opacity: dockerWindow.visible ? 0.62 : 0.0
            Behavior on opacity { NumberAnimation { duration: 160 } }
        }
    }

    Item {
        id: stageRoot
        anchors.fill: parent

        ColumnLayout {
            anchors.centerIn: parent
            width: Math.min(parent.width - 80, 1080)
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
                    accentColor: Theme.accentSky
                    showShadow: true
                }

                RowLayout {
                    id: topBarRow
                    anchors.centerIn: parent
                    spacing: 8

                    // Daemon status dot
                    Rectangle {
                        width: 8
                        height: 8
                        radius: 4
                        color: DockerService.daemonRunning ? Theme.accentEmerald : Theme.accentRose
                        Layout.leftMargin: 4
                    }

                    Text {
                        text: "DOCKER"
                        font.family: Theme.fontMono
                        font.pixelSize: 11
                        font.bold: true
                        color: Theme.textPrimary
                    }

                    // Filter Pills
                    Repeater {
                        model: [
                            { id: "all",     label: `All (${DockerService.summary.total})` },
                            { id: "running", label: `Run (${DockerService.summary.running})` },
                            { id: "stopped", label: `Stop (${DockerService.summary.stopped})` },
                            { id: "images",  label: `Images (${DockerService.summary.images_count})` }
                        ]
                        delegate: Rectangle {
                            required property var modelData
                            readonly property bool active: dockerWindow.activeTab === modelData.id
                            height: 28
                            radius: 14
                            implicitWidth: tabLbl.implicitWidth + 16
                            color: active ? Qt.rgba(1, 1, 1, 0.16) : (tabHover.containsMouse ? Qt.rgba(1, 1, 1, 0.08) : "transparent")
                            border.color: active ? Qt.rgba(1, 1, 1, 0.75) : "transparent"
                            border.width: active ? 1.5 : 0

                            Text {
                                id: tabLbl
                                anchors.centerIn: parent
                                text: modelData.label
                                font.family: Theme.fontFamily
                                font.pixelSize: 11
                                font.bold: active
                                color: active ? Theme.textPrimary : Theme.textSecondary
                            }
                            MouseArea {
                                id: tabHover
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    dockerWindow.activeTab = modelData.id;
                                    dockerWindow.selectedIndex = 0;
                                }
                            }
                        }
                    }

                    Rectangle { width: 1; height: 18; color: Qt.rgba(1, 1, 1, 0.16) }

                    // Search
                    Rectangle {
                        width: 190
                        height: 28
                        radius: 14
                        color: Qt.rgba(0, 0, 0, 0.35)
                        border.color: searchInput.activeFocus ? Theme.accentSky : Qt.rgba(1, 1, 1, 0.12)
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
                                onTextChanged: dockerWindow.selectedIndex = 0
                                Keys.onDownPressed: dockerWindow.moveSelection(1)
                                Keys.onUpPressed: dockerWindow.moveSelection(-1)
                                Keys.onEscapePressed: {
                                    if (text !== "") text = "";
                                    else ShellState.dockerOpen = false;
                                }
                                Text {
                                    anchors.fill: parent
                                    text: "Filter..."
                                    color: Theme.textMuted
                                    font: parent.font
                                    visible: parent.text === ""
                                }
                            }
                        }
                    }

                    // Prune button
                    Rectangle {
                        height: 26
                        radius: 13
                        implicitWidth: pruneTxt.implicitWidth + 14
                        color: pruneHover.containsMouse ? Qt.rgba(Theme.accentAmber.r, Theme.accentAmber.g, Theme.accentAmber.b, 0.24) : Qt.rgba(255, 255, 255, 0.06)
                        Text {
                            id: pruneTxt
                            anchors.centerIn: parent
                            text: "Prune"
                            font.family: Theme.fontMono
                            font.pixelSize: 10
                            font.bold: true
                            color: pruneHover.containsMouse ? Theme.accentAmber : Theme.textSecondary
                        }
                        MouseArea {
                            id: pruneHover
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: DockerService.pruneContainers()
                        }
                    }

                    // Refresh button
                    Rectangle {
                        width: 26
                        height: 26
                        radius: 13
                        color: refHover.containsMouse ? Qt.rgba(255, 255, 255, 0.14) : Qt.rgba(255, 255, 255, 0.06)
                        Text { anchors.centerIn: parent; text: "󰑐"; font.family: Theme.fontMono; font.pixelSize: 13; color: Theme.textPrimary }
                        MouseArea {
                            id: refHover
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                DockerService.refresh();
                                DockerService.updateStats();
                            }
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
                            onClicked: ShellState.dockerOpen = false
                        }
                    }
                }
            }

            // ── Main Split: Left Vertical Curved-Arc + Right Inspector & Logs ──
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
                            if (wheel.angleDelta.y < 0) dockerWindow.moveSelection(1);
                            else if (wheel.angleDelta.y > 0) dockerWindow.moveSelection(-1);
                        }
                    }

                    Text {
                        anchors.centerIn: parent
                        visible: dockerWindow.filteredItems.length === 0
                        text: DockerService.loading ? "Loading Docker..." : "No matching items"
                        font.family: Theme.fontFamily
                        font.pixelSize: 14
                        color: Theme.textMuted
                    }

                    Repeater {
                        model: dockerWindow.filteredItems
                        delegate: Item {
                            id: arcItem
                            required property var modelData
                            required property int index

                            readonly property int diff: index - dockerWindow.selectedIndex
                            readonly property int absDiff: Math.abs(diff)
                            readonly property bool isSelected: diff === 0
                            readonly property bool isRunning: !dockerWindow.isImagesMode && modelData.state === "running"
                            readonly property color itemAccent: dockerWindow.isImagesMode
                                ? Theme.accentViolet
                                : (isRunning ? Theme.accentEmerald : Theme.accentAmber)

                            readonly property real angleRad: Math.max(-1.25, Math.min(1.25, diff * 0.28))
                            readonly property real arcRadius: 210
                            readonly property real cardW: isSelected ? 336 : 302
                            readonly property real cardH: isSelected ? 78 : 64
                            readonly property real centerY: (arcViewport.height - cardH) / 2

                            visible: absDiff <= 4

                            width: cardW
                            height: cardH
                            x: 10 + (Math.cos(angleRad) * arcRadius - (arcRadius - 54))
                            y: centerY + (diff * 74 - (diff === 0 ? 0 : (diff > 0 ? 1 : -1) * (absDiff * (absDiff - 1) * 3.5)))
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
                                color: arcItem.itemAccent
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
                                        width: 10
                                        height: 10
                                        radius: 5
                                        color: arcItem.itemAccent
                                    }

                                    ColumnLayout {
                                        Layout.fillWidth: true
                                        spacing: 2
                                        Text {
                                            Layout.fillWidth: true
                                            text: dockerWindow.isImagesMode
                                                ? (`${modelData.repository}:${modelData.tag}`)
                                                : (modelData.name || "Container")
                                            font.family: Theme.fontFamily
                                            font.pixelSize: isSelected ? 13 : 12
                                            font.bold: isSelected
                                            color: isSelected ? "#ffffff" : Theme.textPrimary
                                            elide: Text.ElideRight
                                        }
                                        Text {
                                            Layout.fillWidth: true
                                            text: dockerWindow.isImagesMode
                                                ? (`${modelData.id} • ${modelData.size || ""}`)
                                                : (modelData.image || "")
                                            font.family: Theme.fontMono
                                            font.pixelSize: 10
                                            color: isSelected ? arcItem.itemAccent : Theme.textMuted
                                            elide: Text.ElideRight
                                        }
                                    }

                                    Text {
                                        visible: !dockerWindow.isImagesMode && arcItem.isRunning
                                        text: modelData.cpu_pct ? `${modelData.cpu_pct}` : "UP"
                                        font.family: Theme.fontMono
                                        font.pixelSize: 10
                                        font.bold: true
                                        color: Theme.accentEmerald
                                    }
                                }

                                MouseArea {
                                    id: itemHover
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: dockerWindow.selectedIndex = index
                                }
                            }
                        }
                    }
                }

                // ── RIGHT: Liquid Glass Live Container Inspector & Logs ─────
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
                        accentColor: Theme.accentSky
                        showShadow: true
                    }

                    ColumnLayout {
                        anchors.fill: parent
                        anchors.margins: 20
                        spacing: 12
                        visible: dockerWindow.selectedItem !== null

                        // Header + Action Buttons
                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 10

                            ColumnLayout {
                                Layout.fillWidth: true
                                spacing: 2
                                Text {
                                    Layout.fillWidth: true
                                    text: dockerWindow.selectedItem
                                        ? (dockerWindow.isImagesMode
                                            ? `${dockerWindow.selectedItem.repository}:${dockerWindow.selectedItem.tag}`
                                            : dockerWindow.selectedItem.name)
                                        : ""
                                    font.family: Theme.fontFamily
                                    font.pixelSize: 16
                                    font.bold: true
                                    color: Theme.textPrimary
                                    elide: Text.ElideRight
                                }
                                Text {
                                    Layout.fillWidth: true
                                    text: dockerWindow.selectedItem
                                        ? (dockerWindow.isImagesMode
                                            ? `ID ${dockerWindow.selectedItem.id} • ${dockerWindow.selectedItem.size || ""}`
                                            : `${dockerWindow.selectedItem.status || dockerWindow.selectedItem.state} • ${dockerWindow.selectedItem.image}`)
                                        : ""
                                    font.family: Theme.fontMono
                                    font.pixelSize: 10
                                    color: Theme.textSecondary
                                    elide: Text.ElideRight
                                }
                            }

                            // Container Actions
                            RowLayout {
                                visible: !dockerWindow.isImagesMode && dockerWindow.selectedItem !== null
                                spacing: 6

                                // Start / Stop
                                Rectangle {
                                    readonly property bool running: dockerWindow.selectedItem && dockerWindow.selectedItem.state === "running"
                                    height: 28
                                    radius: 14
                                    implicitWidth: ssTxt.implicitWidth + 18
                                    color: running ? Qt.rgba(Theme.accentRose.r, Theme.accentRose.g, Theme.accentRose.b, 0.24) : Qt.rgba(Theme.accentEmerald.r, Theme.accentEmerald.g, Theme.accentEmerald.b, 0.24)
                                    border.color: running ? Theme.accentRose : Theme.accentEmerald
                                    border.width: 1
                                    Text {
                                        id: ssTxt
                                        anchors.centerIn: parent
                                        text: parent.running ? "Stop" : "Start"
                                        font.family: Theme.fontFamily
                                        font.pixelSize: 11
                                        font.bold: true
                                        color: Theme.textPrimary
                                    }
                                    MouseArea {
                                        anchors.fill: parent
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: {
                                            if (parent.running) DockerService.stopContainer(dockerWindow.selectedItem.name);
                                            else DockerService.startContainer(dockerWindow.selectedItem.name);
                                        }
                                    }
                                }

                                // Restart
                                Rectangle {
                                    height: 28
                                    radius: 14
                                    implicitWidth: rstTxt.implicitWidth + 16
                                    color: Qt.rgba(255, 255, 255, 0.08)
                                    border.color: Theme.borderDim
                                    border.width: 1
                                    Text { id: rstTxt; anchors.centerIn: parent; text: "Restart"; font.family: Theme.fontFamily; font.pixelSize: 11; color: Theme.textPrimary }
                                    MouseArea {
                                        anchors.fill: parent
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: DockerService.restartContainer(dockerWindow.selectedItem.name)
                                    }
                                }

                                // Exec Shell
                                Rectangle {
                                    visible: dockerWindow.selectedItem && dockerWindow.selectedItem.state === "running"
                                    height: 28
                                    radius: 14
                                    implicitWidth: shTxt.implicitWidth + 16
                                    color: Qt.rgba(Theme.accentSky.r, Theme.accentSky.g, Theme.accentSky.b, 0.2)
                                    border.color: Theme.accentSky
                                    border.width: 1
                                    Text { id: shTxt; anchors.centerIn: parent; text: "Shell"; font.family: Theme.fontFamily; font.pixelSize: 11; font.bold: true; color: Theme.accentSky }
                                    MouseArea {
                                        anchors.fill: parent
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: DockerService.openTerminal(dockerWindow.selectedItem.name)
                                    }
                                }

                                // Remove
                                Rectangle {
                                    height: 28
                                    radius: 14
                                    implicitWidth: rmTxt.implicitWidth + 14
                                    color: Qt.rgba(255, 255, 255, 0.06)
                                    border.color: Theme.borderDim
                                    border.width: 1
                                    Text { id: rmTxt; anchors.centerIn: parent; text: "Rm"; font.family: Theme.fontMono; font.pixelSize: 10; color: Theme.accentRose }
                                    MouseArea {
                                        anchors.fill: parent
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: DockerService.removeContainer(dockerWindow.selectedItem.name)
                                    }
                                }
                            }

                            // Remove Image
                            Rectangle {
                                visible: dockerWindow.isImagesMode && dockerWindow.selectedItem !== null
                                height: 28
                                radius: 14
                                implicitWidth: rmiTxt.implicitWidth + 18
                                color: Qt.rgba(Theme.accentRose.r, Theme.accentRose.g, Theme.accentRose.b, 0.22)
                                border.color: Theme.accentRose
                                border.width: 1
                                Text { id: rmiTxt; anchors.centerIn: parent; text: "Remove Image"; font.family: Theme.fontFamily; font.pixelSize: 11; font.bold: true; color: Theme.textPrimary }
                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: DockerService.removeImage(dockerWindow.selectedItem.id)
                                }
                            }
                        }

                        // Stats Strip
                        RowLayout {
                            visible: !dockerWindow.isImagesMode && dockerWindow.selectedItem !== null
                            Layout.fillWidth: true
                            spacing: 10

                            Repeater {
                                model: dockerWindow.selectedItem ? [
                                    { k: "CPU",   v: dockerWindow.selectedItem.cpu_pct || "—" },
                                    { k: "MEM",   v: dockerWindow.selectedItem.mem_usage || "—" },
                                    { k: "PORTS", v: dockerWindow.selectedItem.ports || "none" }
                                ] : []
                                delegate: Rectangle {
                                    required property var modelData
                                    Layout.fillWidth: true
                                    height: 36
                                    radius: 10
                                    color: Qt.rgba(0, 0, 0, 0.30)
                                    border.color: Theme.borderDim
                                    border.width: 1
                                    RowLayout {
                                        anchors.fill: parent
                                        anchors.leftMargin: 10
                                        anchors.rightMargin: 10
                                        Text { text: modelData.k; font.family: Theme.fontMono; font.pixelSize: 9; font.bold: true; color: Theme.textMuted }
                                        Text { text: modelData.v; font.family: Theme.fontMono; font.pixelSize: 10; color: Theme.textPrimary; elide: Text.ElideRight; Layout.fillWidth: true; horizontalAlignment: Text.AlignRight }
                                    }
                                }
                            }
                        }

                        // Live Logs Header
                        RowLayout {
                            visible: !dockerWindow.isImagesMode
                            Layout.fillWidth: true
                            spacing: 8
                            Text {
                                text: `LIVE LOGS (${dockerWindow.selectedLogLines} lines)`
                                font.family: Theme.fontMono
                                font.pixelSize: 10
                                font.bold: true
                                color: Theme.accentSky
                            }
                            Item { Layout.fillWidth: true }
                            Rectangle {
                                height: 22
                                radius: 11
                                implicitWidth: refLogTxt.implicitWidth + 14
                                color: Qt.rgba(255, 255, 255, 0.06)
                                Text { id: refLogTxt; anchors.centerIn: parent; text: "Refresh Logs"; font.family: Theme.fontMono; font.pixelSize: 9; color: Theme.textSecondary }
                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: if (dockerWindow.selectedItem) DockerService.fetchLogs(dockerWindow.selectedItem.name, dockerWindow.selectedLogLines)
                                }
                            }
                            Rectangle {
                                height: 22
                                radius: 11
                                implicitWidth: cpLogTxt.implicitWidth + 14
                                color: Qt.rgba(255, 255, 255, 0.06)
                                Text { id: cpLogTxt; anchors.centerIn: parent; text: "Copy"; font.family: Theme.fontMono; font.pixelSize: 9; color: Theme.textSecondary }
                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: Quickshell.execDetached(["wl-copy", DockerService.logsContent || ""])
                                }
                            }
                            Rectangle {
                                height: 22
                                radius: 11
                                implicitWidth: tailTxt.implicitWidth + 14
                                color: Qt.rgba(255, 255, 255, 0.06)
                                Text { id: tailTxt; anchors.centerIn: parent; text: "Tail in Kitty"; font.family: Theme.fontMono; font.pixelSize: 9; color: Theme.accentSky }
                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: if (dockerWindow.selectedItem) DockerService.openLiveLogs(dockerWindow.selectedItem.name)
                                }
                            }
                        }

                        // Logs Body
                        Rectangle {
                            visible: !dockerWindow.isImagesMode
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            radius: 12
                            color: Qt.rgba(0, 0, 0, 0.42)
                            border.color: Theme.borderDim
                            border.width: 1
                            clip: true

                            Flickable {
                                id: logFlick
                                anchors.fill: parent
                                anchors.margins: 10
                                contentWidth: width
                                contentHeight: logEdit.implicitHeight
                                clip: true
                                boundsBehavior: Flickable.StopAtBounds

                                ScrollBar.vertical: ScrollBar {
                                    active: true
                                    policy: logFlick.contentHeight > logFlick.height ? ScrollBar.AlwaysOn : ScrollBar.AsNeeded
                                }

                                TextEdit {
                                    id: logEdit
                                    width: logFlick.width - 8
                                    text: DockerService.logsLoading ? "Fetching container logs..." : (DockerService.logsContent || "No logs output.")
                                    font.family: Theme.fontMono
                                    font.pixelSize: 10
                                    color: Theme.textSecondary
                                    wrapMode: TextEdit.Wrap
                                    readOnly: true
                                    selectByMouse: true
                                }
                            }
                        }

                        // Image details placeholder
                        Item {
                            visible: dockerWindow.isImagesMode
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            Text {
                                anchors.centerIn: parent
                                text: dockerWindow.selectedItem
                                    ? `Repository: ${dockerWindow.selectedItem.repository}\nTag: ${dockerWindow.selectedItem.tag}\nID: ${dockerWindow.selectedItem.id}\nSize: ${dockerWindow.selectedItem.size || "—"}`
                                    : ""
                                font.family: Theme.fontMono
                                font.pixelSize: 12
                                color: Theme.textSecondary
                                horizontalAlignment: Text.AlignHCenter
                            }
                        }
                    }
                }
            }
        }
    }
}
