import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import "../theme"
import "../services"
import "../components"

PanelWindow {
    id: switcherWindow

    visible: ShellState.windowSwitcherOpen
    color: "transparent"

    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }

    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.namespace: "quickshell:windowswitcher"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: ShellState.windowSwitcherOpen ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

    // 0 = Top Floor (Live Workspace Overview) | 1 = Bottom Floor (Windows Coverflow)
    property int activeFloor: 1
    property int workspaceIndex: 0
    property int selectedIndex: 0

    readonly property var workspaceList: {
        const list = WindowService.windows || [];
        const wss = ["all"];
        const seen = {};
        for (let i = 0; i < list.length; i++) {
            const ws = String(list[i].workspace_id !== undefined ? list[i].workspace_id : "1");
            if (!seen[ws] && Number(ws) > 0) {
                seen[ws] = true;
                wss.push(ws);
            }
        }
        return wss;
    }

    readonly property string activeWorkspaceFilter: {
        if (workspaceIndex >= 0 && workspaceIndex < workspaceList.length) {
            return workspaceList[workspaceIndex];
        }
        return "all";
    }

    onVisibleChanged: {
        if (visible) {
            searchInput.text = "";
            activeFloor = 1;
            workspaceIndex = 0;
            selectedIndex = 0;
            WindowService.refresh();
            Hyprland.refreshToplevels();
            Qt.callLater(() => stageRoot.forceActiveFocus());
        }
    }

    function findWaylandToplevel(address) {
        if (!address) return null;
        const cleanAddr = String(address).toLowerCase().replace(/^0x/, "");
        const list = Hyprland.toplevels.values || [];
        for (let i = 0; i < list.length; i++) {
            const tl = list[i];
            if (!tl) continue;
            const tlAddr = String(tl.address || "").toLowerCase().replace(/^0x/, "");
            if (tlAddr === cleanAddr) {
                return tl.wayland || null;
            }
        }
        return null;
    }

    function windowsForWs(wsKey) {
        const list = WindowService.windows || [];
        if (wsKey === "all") return list.filter(w => (w.workspace_id || 0) > 0);
        return list.filter(w => String(w.workspace_id) === wsKey);
    }

    function getFilteredWindows() {
        const list = WindowService.windows || [];
        const q = searchInput.text.toLowerCase().trim();
        return list.filter(w => {
            if (activeWorkspaceFilter !== "all" && String(w.workspace_id) !== activeWorkspaceFilter) {
                return false;
            }
            if (q.length > 0) {
                const title = (w.title || "").toLowerCase();
                const cls = (w.class || "").toLowerCase();
                const cat = (w.category_label || "").toLowerCase();
                const ws = String(w.workspace_id || "");
                return title.includes(q) || cls.includes(q) || cat.includes(q) || ws.includes(q);
            }
            return true;
        });
    }

    readonly property var filteredWindows: {
        const _dummy = WindowService.windows;
        const _q = searchInput.text;
        const _ws = activeWorkspaceFilter;
        return switcherWindow.getFilteredWindows();
    }

    function jumpToSelected() {
        if (activeFloor === 0) {
            if (activeWorkspaceFilter !== "all") {
                const wsNum = parseInt(activeWorkspaceFilter, 10);
                ShellState.windowSwitcherOpen = false;
                if (!isNaN(wsNum)) {
                    Quickshell.execDetached(["hyprctl", "eval", `hl.dispatch(hl.dsp.focus({ workspace = ${wsNum} }))`]);
                }
            } else {
                activeFloor = 1;
            }
            return;
        }
        const list = switcherWindow.filteredWindows;
        if (list && list.length > 0) {
            const idx = Math.max(0, Math.min(selectedIndex, list.length - 1));
            const target = list[idx];
            if (target && target.address) {
                ShellState.windowSwitcherOpen = false;
                WindowService.focusWindow(target.address);
            }
        }
    }

    function closeSelected() {
        if (activeFloor !== 1) return;
        const list = switcherWindow.filteredWindows;
        if (list && list.length > 0) {
            const idx = Math.max(0, Math.min(selectedIndex, list.length - 1));
            const target = list[idx];
            if (target && target.address) {
                WindowService.closeWindow(target.address);
            }
        }
    }

    function moveHorizontal(delta) {
        if (activeFloor === 0) {
            const len = workspaceList.length;
            if (len > 0) {
                workspaceIndex = (workspaceIndex + delta + len) % len;
                selectedIndex = 0;
            }
        } else {
            const len = filteredWindows.length;
            if (len > 0) {
                selectedIndex = (selectedIndex + delta + len) % len;
            }
        }
    }

    // ── Backdrop Dimmer ─────────────────────────────────────────────────────
    MouseArea {
        anchors.fill: parent
        onClicked: ShellState.windowSwitcherOpen = false

        Rectangle {
            anchors.fill: parent
            color: "#000000"
            opacity: switcherWindow.visible ? 0.58 : 0.0
            Behavior on opacity { NumberAnimation { duration: 160 } }
        }
    }

    // ── Floating 2-Floor Stage ──────────────────────────────────────────────
    Item {
        id: stageRoot
        anchors.fill: parent
        focus: true

        Keys.onEscapePressed: {
            if (searchInput.text !== "") searchInput.text = "";
            else ShellState.windowSwitcherOpen = false;
        }
        Keys.onReturnPressed: switcherWindow.jumpToSelected()
        Keys.onDeletePressed: switcherWindow.closeSelected()
        Keys.onUpPressed: switcherWindow.activeFloor = 0
        Keys.onDownPressed: switcherWindow.activeFloor = 1
        Keys.onTabPressed: event => {
            event.accepted = true;
            switcherWindow.moveHorizontal(1);
        }
        Keys.onBacktabPressed: event => {
            event.accepted = true;
            switcherWindow.moveHorizontal(-1);
        }
        Keys.onRightPressed: switcherWindow.moveHorizontal(1)
        Keys.onLeftPressed: switcherWindow.moveHorizontal(-1)
        Keys.onPressed: event => {
            if (event.key === Qt.Key_Slash) {
                event.accepted = true;
                searchInput.forceActiveFocus();
            }
        }

        ColumnLayout {
            anchors.centerIn: parent
            width: Math.min(parent.width - 80, 1200)
            spacing: 16

            // ── Compact Top Search & Status Pill ────────────────────────────
            Rectangle {
                Layout.alignment: Qt.AlignHCenter
                height: 40
                radius: 20
                implicitWidth: topPillRow.implicitWidth + 24
                color: ShellState.glassEnabled ? Qt.rgba(Theme.bgBase.r, Theme.bgBase.g, Theme.bgBase.b, 0.68) : Theme.bgModal
                border.color: Qt.rgba(1, 1, 1, 0.16)
                border.width: 1

                LiquidGlassSurface {
                    radius: 20
                    visible: ShellState.glassEnabled
                    accentColor: Theme.accentCyan
                    showShadow: true
                }

                RowLayout {
                    id: topPillRow
                    anchors.centerIn: parent
                    spacing: 10

                    Text {
                        text: "󱂬"
                        font.family: Theme.fontMono
                        font.pixelSize: 15
                        color: Theme.accentCyan
                    }
                    Text {
                        text: switcherWindow.activeWorkspaceFilter === "all"
                            ? `All Workspaces (${switcherWindow.filteredWindows.length})`
                            : `Workspace ${switcherWindow.activeWorkspaceFilter} (${switcherWindow.filteredWindows.length})`
                        font.family: Theme.fontFamily
                        font.pixelSize: 12
                        font.bold: true
                        color: Theme.textPrimary
                    }

                    Rectangle { width: 1; height: 16; color: Qt.rgba(1, 1, 1, 0.16) }

                    Rectangle {
                        width: 190
                        height: 26
                        radius: 13
                        color: Qt.rgba(0, 0, 0, 0.35)
                        border.color: searchInput.activeFocus ? Theme.accentCyan : Qt.rgba(1, 1, 1, 0.12)
                        border.width: 1
                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: 10
                            anchors.rightMargin: 10
                            spacing: 6
                            Text { text: "󰍉"; font.family: Theme.fontMono; font.pixelSize: 11; color: Theme.textMuted }
                            TextInput {
                                id: searchInput
                                Layout.fillWidth: true
                                color: Theme.textPrimary
                                font.family: Theme.fontFamily
                                font.pixelSize: 11
                                clip: true
                                onTextChanged: switcherWindow.selectedIndex = 0
                                Keys.onEscapePressed: {
                                    if (text !== "") text = "";
                                    else ShellState.windowSwitcherOpen = false;
                                }
                                Keys.onReturnPressed: switcherWindow.jumpToSelected()
                                Keys.onUpPressed: { switcherWindow.activeFloor = 0; stageRoot.forceActiveFocus(); }
                                Keys.onDownPressed: { switcherWindow.activeFloor = 1; stageRoot.forceActiveFocus(); }
                                Text {
                                    anchors.fill: parent
                                    text: "Filter (/ to search)..."
                                    color: Theme.textMuted
                                    font: parent.font
                                    visible: parent.text === ""
                                }
                            }
                        }
                    }

                    Rectangle {
                        width: 24
                        height: 24
                        radius: 12
                        color: closeHover.containsMouse ? Qt.rgba(1, 0.35, 0.35, 0.28) : "transparent"
                        Text { anchors.centerIn: parent; text: "✕"; font.pixelSize: 11; color: Theme.textSecondary }
                        MouseArea {
                            id: closeHover
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: ShellState.windowSwitcherOpen = false
                        }
                    }
                }
            }

            // ════════════════════════════════════════════════════════════════
            // FLOOR 0: Live Workspace Overview (Mini Exposé Cards)
            // ════════════════════════════════════════════════════════════════
            Item {
                id: floor0Container
                Layout.fillWidth: true
                Layout.preferredHeight: switcherWindow.activeFloor === 0 ? 184 : 118
                opacity: switcherWindow.activeFloor === 0 ? 1.0 : 0.56
                Behavior on Layout.preferredHeight { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
                Behavior on opacity { NumberAnimation { duration: 180 } }

                readonly property int sliceW: 84
                readonly property int centerW: switcherWindow.activeFloor === 0 ? 310 : 210
                readonly property int gap: 10

                function xFor(idx) {
                    const cStart = (width - centerW) / 2;
                    if (idx === switcherWindow.workspaceIndex) return cStart;
                    if (idx < switcherWindow.workspaceIndex) return cStart - (switcherWindow.workspaceIndex - idx) * (sliceW + gap);
                    return cStart + centerW + gap + (idx - switcherWindow.workspaceIndex - 1) * (sliceW + gap);
                }

                Rectangle {
                    anchors.top: parent.top
                    anchors.left: parent.left
                    z: 30
                    height: 22
                    radius: 11
                    implicitWidth: wsFloorBadge.implicitWidth + 14
                    color: switcherWindow.activeFloor === 0 ? Theme.accentSky : Qt.rgba(0, 0, 0, 0.55)
                    border.color: switcherWindow.activeFloor === 0 ? Theme.accentSky : Theme.borderDim
                    border.width: 1
                    Text {
                        id: wsFloorBadge
                        anchors.centerIn: parent
                        text: "WORKSPACES"
                        font.family: Theme.fontMono
                        font.pixelSize: 9
                        font.bold: true
                        color: switcherWindow.activeFloor === 0 ? "#071018" : Theme.textSecondary
                    }
                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: switcherWindow.activeFloor = 0
                    }
                }

                Repeater {
                    model: switcherWindow.workspaceList
                    delegate: Item {
                        id: wsCardWrap
                        required property string modelData
                        required property int index
                        readonly property bool isSelected: switcherWindow.workspaceIndex === index
                        readonly property int dist: Math.abs(index - switcherWindow.workspaceIndex)
                        readonly property var wsWins: switcherWindow.windowsForWs(modelData)

                        width: isSelected ? floor0Container.centerW : floor0Container.sliceW
                        height: isSelected ? floor0Container.height : Math.max(82, floor0Container.height - 20 - dist * 6)
                        x: floor0Container.xFor(index)
                        anchors.verticalCenter: parent.verticalCenter
                        z: isSelected ? 20 : (15 - Math.min(14, dist))
                        opacity: isSelected ? 1.0 : Math.max(0.22, 0.9 - dist * 0.14)
                        visible: x + width > -100 && x < floor0Container.width + 100

                        Behavior on x { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
                        Behavior on width { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
                        Behavior on height { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }

                        Rectangle {
                            anchors.fill: parent
                            radius: isSelected ? 16 : 12
                            color: Qt.rgba(Theme.bgBase.r, Theme.bgBase.g, Theme.bgBase.b, 0.78)
                            border.color: isSelected
                                ? (switcherWindow.activeFloor === 0 ? "#ffffff" : Theme.accentSky)
                                : Qt.rgba(1, 1, 1, 0.16)
                            border.width: isSelected ? 2 : 1
                            clip: true

                            // Mini live thumbnails inside expanded workspace card
                            Row {
                                visible: isSelected && wsCardWrap.wsWins.length > 0
                                anchors {
                                    top: parent.top
                                    left: parent.left
                                    right: parent.right
                                    bottom: wsFooter.top
                                    margins: 8
                                }
                                spacing: 6

                                Repeater {
                                    model: wsCardWrap.wsWins.slice(0, 3)
                                    delegate: Rectangle {
                                        required property var modelData
                                        readonly property var tl: switcherWindow.findWaylandToplevel(modelData.address)
                                        readonly property int shownCount: Math.min(3, wsCardWrap.wsWins.length)
                                        width: Math.max(30, (parent.width - (shownCount - 1) * 6) / shownCount)
                                        height: parent.height
                                        radius: 8
                                        color: Qt.rgba(1, 1, 1, 0.06)
                                        border.color: Qt.rgba(1, 1, 1, 0.14)
                                        border.width: 1
                                        clip: true

                                        Text {
                                            anchors.centerIn: parent
                                            text: modelData.glyph || "🪟"
                                            font.pixelSize: 18
                                            opacity: 0.6
                                        }

                                        ScreencopyView {
                                            anchors.fill: parent
                                            captureSource: parent.tl
                                            live: switcherWindow.visible && wsCardWrap.visible
                                            paintCursor: false
                                            visible: captureSource !== null
                                        }
                                    }
                                }
                            }

                            // Collapsed slice indicator
                            ColumnLayout {
                                visible: !isSelected
                                anchors.centerIn: parent
                                spacing: 2
                                Text {
                                    Layout.alignment: Qt.AlignHCenter
                                    text: wsCardWrap.modelData === "all" ? "ALL" : `W${wsCardWrap.modelData}`
                                    font.family: Theme.fontMono
                                    font.pixelSize: 13
                                    font.bold: true
                                    color: Theme.textPrimary
                                }
                                Text {
                                    Layout.alignment: Qt.AlignHCenter
                                    text: `${wsCardWrap.wsWins.length}`
                                    font.family: Theme.fontMono
                                    font.pixelSize: 10
                                    color: Theme.textMuted
                                }
                            }

                            // Workspace Card Footer
                            RowLayout {
                                id: wsFooter
                                visible: isSelected
                                anchors {
                                    bottom: parent.bottom
                                    left: parent.left
                                    right: parent.right
                                    margins: 10
                                }
                                height: 22
                                Text {
                                    text: wsCardWrap.modelData === "all" ? "All Workspaces" : `Workspace ${wsCardWrap.modelData}`
                                    font.family: Theme.fontFamily
                                    font.pixelSize: 12
                                    font.bold: true
                                    color: Theme.textPrimary
                                }
                                Item { Layout.fillWidth: true }
                                Text {
                                    text: `${wsCardWrap.wsWins.length} win${wsCardWrap.wsWins.length === 1 ? "" : "s"}`
                                    font.family: Theme.fontMono
                                    font.pixelSize: 10
                                    color: Theme.accentSky
                                }
                            }

                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    switcherWindow.activeFloor = 0;
                                    if (switcherWindow.workspaceIndex === index) {
                                        switcherWindow.jumpToSelected();
                                    } else {
                                        switcherWindow.workspaceIndex = index;
                                        switcherWindow.selectedIndex = 0;
                                    }
                                }
                            }
                        }
                    }
                }
            }

            // ════════════════════════════════════════════════════════════════
            // FLOOR 1: Live Windows Coverflow (Vertical-Slice Accordion)
            // ════════════════════════════════════════════════════════════════
            Item {
                id: carouselViewport
                Layout.fillWidth: true
                Layout.preferredHeight: switcherWindow.activeFloor === 1 ? 370 : 280
                opacity: switcherWindow.activeFloor === 1 ? 1.0 : 0.56
                Behavior on Layout.preferredHeight { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
                Behavior on opacity { NumberAnimation { duration: 180 } }

                readonly property int sliceW: 68
                readonly property int centerW: switcherWindow.activeFloor === 1 ? 520 : 400
                readonly property int gap: 10
                readonly property int count: switcherWindow.filteredWindows.length

                function xForIndex(idx) {
                    const centerStart = (width - centerW) / 2;
                    if (idx === switcherWindow.selectedIndex) return centerStart;
                    if (idx < switcherWindow.selectedIndex) return centerStart - (switcherWindow.selectedIndex - idx) * (sliceW + gap);
                    return centerStart + centerW + gap + (idx - switcherWindow.selectedIndex - 1) * (sliceW + gap);
                }

                Rectangle {
                    anchors.top: parent.top
                    anchors.left: parent.left
                    z: 30
                    height: 22
                    radius: 11
                    implicitWidth: winFloorBadge.implicitWidth + 14
                    color: switcherWindow.activeFloor === 1 ? Theme.accentCyan : Qt.rgba(0, 0, 0, 0.55)
                    border.color: switcherWindow.activeFloor === 1 ? Theme.accentCyan : Theme.borderDim
                    border.width: 1
                    Text {
                        id: winFloorBadge
                        anchors.centerIn: parent
                        text: `WINDOWS (${carouselViewport.count})`
                        font.family: Theme.fontMono
                        font.pixelSize: 9
                        font.bold: true
                        color: switcherWindow.activeFloor === 1 ? "#071018" : Theme.textSecondary
                    }
                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: switcherWindow.activeFloor = 1
                    }
                }

                Text {
                    anchors.centerIn: parent
                    visible: carouselViewport.count === 0
                    text: "No windows in this workspace"
                    font.family: Theme.fontFamily
                    font.pixelSize: 14
                    color: Theme.textMuted
                }

                Repeater {
                    model: switcherWindow.filteredWindows
                    delegate: Item {
                        id: sliceContainer
                        required property var modelData
                        required property int index

                        readonly property bool isSelected: switcherWindow.selectedIndex === index
                        readonly property int dist: Math.abs(index - switcherWindow.selectedIndex)
                        readonly property color winAccent: modelData.accent_color ? modelData.accent_color : Theme.accentCyan
                        readonly property var waylandToplevel: switcherWindow.findWaylandToplevel(modelData.address)

                        width: isSelected ? carouselViewport.centerW : carouselViewport.sliceW
                        height: isSelected ? carouselViewport.height : Math.max(200, carouselViewport.height - 32 - dist * 14)
                        x: carouselViewport.xForIndex(index)
                        anchors.verticalCenter: parent.verticalCenter
                        z: isSelected ? 20 : (15 - Math.min(14, dist))

                        opacity: isSelected ? 1.0 : Math.max(0.18, 0.92 - dist * 0.14)
                        visible: x + width > -110 && x < carouselViewport.width + 110

                        Behavior on x { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
                        Behavior on width { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
                        Behavior on height { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }

                        Rectangle {
                            anchors.fill: parent
                            radius: isSelected ? 18 : 14
                            color: Qt.rgba(Theme.bgBase.r, Theme.bgBase.g, Theme.bgBase.b, 0.85)
                            border.color: isSelected && switcherWindow.activeFloor === 1
                                ? "#ffffff"
                                : (isSelected ? winAccent : Qt.rgba(1, 1, 1, 0.16))
                            border.width: isSelected && switcherWindow.activeFloor === 1 ? 2 : 1
                            clip: true

                            // Fallback gradient + glyph
                            Rectangle {
                                anchors.fill: parent
                                gradient: Gradient {
                                    GradientStop { position: 0.0; color: Qt.rgba(winAccent.r, winAccent.g, winAccent.b, 0.22) }
                                    GradientStop { position: 1.0; color: Qt.rgba(0.05, 0.07, 0.11, 0.96) }
                                }
                                Text {
                                    anchors.centerIn: parent
                                    text: modelData.glyph || "🪟"
                                    font.pixelSize: isSelected ? 52 : 24
                                    opacity: 0.55
                                }
                            }

                            // LIVE WINDOW PREVIEW
                            ScreencopyView {
                                anchors.centerIn: parent
                                width: isSelected ? parent.width : Math.max(parent.width, 300)
                                height: parent.height
                                captureSource: sliceContainer.waylandToplevel
                                live: switcherWindow.visible && sliceContainer.visible
                                paintCursor: false
                                visible: captureSource !== null
                            }

                            // Bottom scrim
                            Rectangle {
                                anchors.bottom: parent.bottom
                                anchors.left: parent.left
                                anchors.right: parent.right
                                height: isSelected ? 96 : 64
                                gradient: Gradient {
                                    GradientStop { position: 0.0; color: "transparent" }
                                    GradientStop { position: 0.45; color: Qt.rgba(0, 0, 0, 0.55) }
                                    GradientStop { position: 1.0; color: Qt.rgba(0, 0, 0, 0.90) }
                                }
                            }

                            // Close button
                            Rectangle {
                                anchors.top: parent.top
                                anchors.right: parent.right
                                anchors.margins: 10
                                width: 26
                                height: 26
                                radius: 13
                                visible: isSelected
                                color: killHover.containsMouse ? Qt.rgba(1, 0.3, 0.3, 0.85) : Qt.rgba(0, 0, 0, 0.55)
                                border.color: Qt.rgba(1, 1, 1, 0.2)
                                border.width: 1
                                Text { anchors.centerIn: parent; text: "✕"; font.pixelSize: 10; color: "#ffffff" }
                                MouseArea {
                                    id: killHover
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: mouse => {
                                        mouse.accepted = true;
                                        WindowService.closeWindow(modelData.address);
                                    }
                                }
                            }

                            // Expanded info
                            RowLayout {
                                visible: isSelected
                                anchors {
                                    bottom: parent.bottom
                                    left: parent.left
                                    right: parent.right
                                    margins: 14
                                }
                                spacing: 10

                                Rectangle {
                                    width: 34
                                    height: 34
                                    radius: 10
                                    color: Qt.rgba(winAccent.r, winAccent.g, winAccent.b, 0.25)
                                    border.color: Qt.rgba(winAccent.r, winAccent.g, winAccent.b, 0.6)
                                    border.width: 1
                                    Text { anchors.centerIn: parent; text: modelData.glyph || "🪟"; font.pixelSize: 16 }
                                }

                                ColumnLayout {
                                    Layout.fillWidth: true
                                    spacing: 1
                                    Text {
                                        Layout.fillWidth: true
                                        text: modelData.title || "Untitled Window"
                                        font.family: Theme.fontFamily
                                        font.pixelSize: 13
                                        font.bold: true
                                        color: "#ffffff"
                                        elide: Text.ElideRight
                                    }
                                    Text {
                                        text: `${modelData.category_label || modelData.class || "APP"} • WS ${modelData.workspace_id}`
                                        font.family: Theme.fontMono
                                        font.pixelSize: 10
                                        color: winAccent
                                    }
                                }

                                Rectangle {
                                    height: 26
                                    radius: 13
                                    implicitWidth: focusHintTxt.implicitWidth + 16
                                    color: Qt.rgba(1, 1, 1, 0.16)
                                    border.color: Qt.rgba(1, 1, 1, 0.35)
                                    border.width: 1
                                    Text {
                                        id: focusHintTxt
                                        anchors.centerIn: parent
                                        text: "↵ Focus"
                                        font.family: Theme.fontMono
                                        font.pixelSize: 10
                                        font.bold: true
                                        color: "#ffffff"
                                    }
                                }
                            }

                            // Collapsed slice badge
                            ColumnLayout {
                                visible: !isSelected
                                anchors.bottom: parent.bottom
                                anchors.horizontalCenter: parent.horizontalCenter
                                anchors.bottomMargin: 10
                                spacing: 3
                                Text { Layout.alignment: Qt.AlignHCenter; text: modelData.glyph || "🪟"; font.pixelSize: 15 }
                                Text {
                                    Layout.alignment: Qt.AlignHCenter
                                    text: modelData.workspace_id < 0 ? "SP" : `W${modelData.workspace_id}`
                                    font.family: Theme.fontMono
                                    font.pixelSize: 10
                                    font.bold: true
                                    color: Theme.textSecondary
                                }
                            }

                            MouseArea {
                                anchors.fill: parent
                                z: -1
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    switcherWindow.activeFloor = 1;
                                    if (isSelected) switcherWindow.jumpToSelected();
                                    else switcherWindow.selectedIndex = index;
                                }
                            }
                        }
                    }
                }
            }

            // ── Keyboard Hint ───────────────────────────────────────────────
            Text {
                Layout.alignment: Qt.AlignHCenter
                text: "↑ ↓ Switch Floor (Workspaces / Windows)  •  ← → Browse  •  ↵ Jump  •  Del Close  •  Esc Close"
                font.family: Theme.fontMono
                font.pixelSize: 10
                color: Theme.textMuted
            }
        }
    }
}
