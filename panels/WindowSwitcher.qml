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

    property string activeWorkspaceFilter: "all"
    property int selectedIndex: 0

    onVisibleChanged: {
        if (visible) {
            searchInput.text = "";
            activeWorkspaceFilter = "all";
            selectedIndex = 0;
            WindowService.refresh();
            Hyprland.refreshToplevels();
            Qt.callLater(() => searchInput.forceActiveFocus());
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

    function getWorkspaces() {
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
        const list = switcherWindow.filteredWindows;
        if (list && list.length > 0) {
            const idx = Math.max(0, Math.min(selectedIndex, list.length - 1));
            const target = list[idx];
            if (target && target.address) {
                WindowService.closeWindow(target.address);
            }
        }
    }

    function moveSelection(delta) {
        const len = filteredWindows.length;
        if (len <= 0) return;
        selectedIndex = (selectedIndex + delta + len) % len;
    }

    // ── Backdrop Dimmer ─────────────────────────────────────────────────────
    MouseArea {
        anchors.fill: parent
        onClicked: ShellState.windowSwitcherOpen = false

        Rectangle {
            anchors.fill: parent
            color: "#000000"
            opacity: switcherWindow.visible ? 0.56 : 0.0
            Behavior on opacity { NumberAnimation { duration: 160 } }
        }
    }

    // ── Floating Stage (No outer box — directly over dimmed desktop) ─────────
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
        Keys.onTabPressed: event => {
            event.accepted = true;
            switcherWindow.moveSelection(1);
        }
        Keys.onBacktabPressed: event => {
            event.accepted = true;
            switcherWindow.moveSelection(-1);
        }
        Keys.onRightPressed: switcherWindow.moveSelection(1)
        Keys.onLeftPressed: switcherWindow.moveSelection(-1)

        // ── Floating Top Pill Bar (matches reference screenshot) ────────────
        Rectangle {
            id: topPillBar
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.bottom: carouselViewport.top
            anchors.bottomMargin: 22
            height: 44
            radius: 22
            implicitWidth: Math.min(parent.width - 64, topBarRow.implicitWidth + 24)
            color: ShellState.glassEnabled ? Qt.rgba(Theme.bgBase.r, Theme.bgBase.g, Theme.bgBase.b, 0.65) : Theme.bgModal
            border.color: Qt.rgba(1, 1, 1, 0.16)
            border.width: 1

            LiquidGlassSurface {
                radius: 22
                visible: ShellState.glassEnabled
                accentColor: Theme.accentCyan
                showShadow: true
            }

            RowLayout {
                id: topBarRow
                anchors.centerIn: parent
                spacing: 8

                // Stage icon
                Text {
                    text: "󱂬"
                    font.family: Theme.fontMono
                    font.pixelSize: 15
                    color: Theme.accentCyan
                    Layout.leftMargin: 4
                    Layout.rightMargin: 2
                }

                // Workspace Filter Pills
                Repeater {
                    model: switcherWindow.getWorkspaces()
                    delegate: Rectangle {
                        required property string modelData
                        readonly property bool active: switcherWindow.activeWorkspaceFilter === modelData
                        height: 28
                        radius: 14
                        implicitWidth: wsLabel.implicitWidth + 18
                        color: active ? Qt.rgba(1, 1, 1, 0.16) : (wsHover.containsMouse ? Qt.rgba(1, 1, 1, 0.08) : "transparent")
                        border.color: active ? Qt.rgba(1, 1, 1, 0.75) : "transparent"
                        border.width: active ? 1.5 : 0

                        Text {
                            id: wsLabel
                            anchors.centerIn: parent
                            text: modelData === "all" ? "All" : `WS ${modelData}`
                            font.family: Theme.fontFamily
                            font.pixelSize: 12
                            font.bold: active
                            color: active ? Theme.textPrimary : Theme.textSecondary
                        }

                        MouseArea {
                            id: wsHover
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                switcherWindow.activeWorkspaceFilter = modelData;
                                switcherWindow.selectedIndex = 0;
                            }
                        }
                    }
                }

                // Divider
                Rectangle {
                    width: 1
                    height: 18
                    color: Qt.rgba(1, 1, 1, 0.16)
                    Layout.leftMargin: 2
                    Layout.rightMargin: 2
                }

                // Inline Search Input
                Rectangle {
                    width: 170
                    height: 28
                    radius: 14
                    color: Qt.rgba(0, 0, 0, 0.35)
                    border.color: searchInput.activeFocus ? Theme.accentCyan : Qt.rgba(1, 1, 1, 0.12)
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
                            onTextChanged: switcherWindow.selectedIndex = 0
                            Keys.onEscapePressed: {
                                if (text !== "") text = "";
                                else ShellState.windowSwitcherOpen = false;
                            }
                            Keys.onReturnPressed: switcherWindow.jumpToSelected()
                            Keys.onTabPressed: event => {
                                event.accepted = true;
                                switcherWindow.moveSelection(1);
                            }
                            Keys.onBacktabPressed: event => {
                                event.accepted = true;
                                switcherWindow.moveSelection(-1);
                            }
                            Keys.onRightPressed: event => {
                                if (text === "") { event.accepted = true; switcherWindow.moveSelection(1); }
                            }
                            Keys.onLeftPressed: event => {
                                if (text === "") { event.accepted = true; switcherWindow.moveSelection(-1); }
                            }
                            Text {
                                anchors.fill: parent
                                text: "Search..."
                                color: Theme.textMuted
                                font: parent.font
                                visible: parent.text === ""
                            }
                        }
                    }
                }

                // Close button
                Rectangle {
                    width: 26
                    height: 26
                    radius: 13
                    color: closePillHover.containsMouse ? Qt.rgba(1, 0.35, 0.35, 0.28) : "transparent"
                    Text {
                        anchors.centerIn: parent
                        text: "✕"
                        font.pixelSize: 11
                        color: Theme.textSecondary
                    }
                    MouseArea {
                        id: closePillHover
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: ShellState.windowSwitcherOpen = false
                    }
                }
            }
        }

        // ── Horizontal Accordion / Coverflow Strip ──────────────────────────
        Item {
            id: carouselViewport
            anchors.centerIn: parent
            anchors.verticalCenterOffset: 16
            width: parent.width - 80
            height: 410

            readonly property int sliceW: 72
            readonly property int centerW: 540
            readonly property int gap: 10
            readonly property int count: switcherWindow.filteredWindows.length

            // Compute X position of item `idx` so `selectedIndex` stays centered!
            function xForIndex(idx) {
                const centerStart = (width - centerW) / 2;
                if (idx === switcherWindow.selectedIndex) {
                    return centerStart;
                } else if (idx < switcherWindow.selectedIndex) {
                    const dist = switcherWindow.selectedIndex - idx;
                    return centerStart - dist * (sliceW + gap);
                } else {
                    const dist = idx - switcherWindow.selectedIndex;
                    return centerStart + centerW + gap + (dist - 1) * (sliceW + gap);
                }
            }

            // Empty state
            Text {
                anchors.centerIn: parent
                visible: carouselViewport.count === 0
                text: "No matching windows"
                font.family: Theme.fontFamily
                font.pixelSize: 15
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
                    height: isSelected ? 396 : Math.max(270, 356 - dist * 16)
                    x: carouselViewport.xForIndex(index)
                    anchors.verticalCenter: parent.verticalCenter
                    z: isSelected ? 20 : (15 - Math.min(14, dist))

                    opacity: isSelected ? 1.0 : Math.max(0.18, 0.92 - dist * 0.14)
                    visible: x + width > -120 && x < carouselViewport.width + 120

                    Behavior on x { NumberAnimation { duration: 240; easing.type: Easing.OutCubic } }
                    Behavior on width { NumberAnimation { duration: 240; easing.type: Easing.OutCubic } }
                    Behavior on height { NumberAnimation { duration: 240; easing.type: Easing.OutCubic } }
                    Behavior on opacity { NumberAnimation { duration: 200 } }

                    // Outer Glow for Selected Center Card
                    Rectangle {
                        anchors.centerIn: parent
                        width: parent.width + 14
                        height: parent.height + 14
                        radius: 24
                        visible: isSelected
                        color: winAccent
                        opacity: 0.16
                    }

                    // Card / Slice Surface
                    Rectangle {
                        id: sliceCard
                        anchors.fill: parent
                        radius: isSelected ? 18 : 14
                        color: Qt.rgba(Theme.bgBase.r, Theme.bgBase.g, Theme.bgBase.b, 0.85)
                        border.color: isSelected
                            ? Qt.rgba(1, 1, 1, 0.85)
                            : (sliceHover.containsMouse ? Qt.rgba(1, 1, 1, 0.4) : Qt.rgba(1, 1, 1, 0.14))
                        border.width: isSelected ? 2 : 1
                        clip: true

                        // Fallback gradient + glyph if ScreencopyView has no frame yet
                        Rectangle {
                            anchors.fill: parent
                            gradient: Gradient {
                                GradientStop { position: 0.0; color: Qt.rgba(winAccent.r, winAccent.g, winAccent.b, 0.22) }
                                GradientStop { position: 1.0; color: Qt.rgba(0.05, 0.07, 0.11, 0.96) }
                            }
                            Text {
                                anchors.centerIn: parent
                                text: modelData.glyph || "🪟"
                                font.pixelSize: isSelected ? 54 : 26
                                opacity: 0.55
                            }
                        }

                        // LIVE WINDOW PREVIEW (ScreencopyView)
                        ScreencopyView {
                            id: livePreview
                            anchors.centerIn: parent
                            width: isSelected ? parent.width : Math.max(parent.width, 320)
                            height: parent.height
                            captureSource: sliceContainer.waylandToplevel
                            live: switcherWindow.visible && sliceContainer.visible
                            paintCursor: false
                            visible: captureSource !== null
                        }

                        // Bottom gradient overlay for legibility
                        Rectangle {
                            anchors.bottom: parent.bottom
                            anchors.left: parent.left
                            anchors.right: parent.right
                            height: isSelected ? 110 : 72
                            gradient: Gradient {
                                GradientStop { position: 0.0; color: "transparent" }
                                GradientStop { position: 0.45; color: Qt.rgba(0, 0, 0, 0.55) }
                                GradientStop { position: 1.0; color: Qt.rgba(0, 0, 0, 0.90) }
                            }
                        }

                        // Top-right Close button (only on expanded center card)
                        Rectangle {
                            anchors.top: parent.top
                            anchors.right: parent.right
                            anchors.margins: 12
                            width: 28
                            height: 28
                            radius: 14
                            visible: isSelected
                            color: killHover.containsMouse ? Qt.rgba(1, 0.3, 0.3, 0.85) : Qt.rgba(0, 0, 0, 0.55)
                            border.color: Qt.rgba(1, 1, 1, 0.2)
                            border.width: 1
                            Text {
                                anchors.centerIn: parent
                                text: "✕"
                                font.pixelSize: 11
                                color: "#ffffff"
                            }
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

                        // Expanded Center Card Info Overlay
                        RowLayout {
                            visible: isSelected
                            anchors {
                                bottom: parent.bottom
                                left: parent.left
                                right: parent.right
                                margins: 16
                            }
                            spacing: 12

                            Rectangle {
                                width: 38
                                height: 38
                                radius: 11
                                color: Qt.rgba(winAccent.r, winAccent.g, winAccent.b, 0.25)
                                border.color: Qt.rgba(winAccent.r, winAccent.g, winAccent.b, 0.6)
                                border.width: 1
                                Text {
                                    anchors.centerIn: parent
                                    text: modelData.glyph || "🪟"
                                    font.pixelSize: 18
                                }
                            }

                            ColumnLayout {
                                Layout.fillWidth: true
                                spacing: 2
                                Text {
                                    Layout.fillWidth: true
                                    text: modelData.title || "Untitled Window"
                                    font.family: Theme.fontFamily
                                    font.pixelSize: 14
                                    font.bold: true
                                    color: "#ffffff"
                                    elide: Text.ElideRight
                                }
                                RowLayout {
                                    spacing: 8
                                    Text {
                                        text: modelData.category_label || modelData.class || "APP"
                                        font.family: Theme.fontMono
                                        font.pixelSize: 10
                                        font.bold: true
                                        color: winAccent
                                    }
                                    Text {
                                        text: "•"
                                        color: Theme.textMuted
                                        font.pixelSize: 10
                                    }
                                    Text {
                                        text: modelData.workspace_id < 0 ? "Scratchpad" : `Workspace ${modelData.workspace_id}`
                                        font.family: Theme.fontMono
                                        font.pixelSize: 10
                                        color: Theme.textSecondary
                                    }
                                }
                            }

                            Rectangle {
                                height: 28
                                radius: 14
                                implicitWidth: focusHintTxt.implicitWidth + 20
                                color: Qt.rgba(1, 1, 1, 0.16)
                                border.color: Qt.rgba(1, 1, 1, 0.35)
                                border.width: 1
                                Text {
                                    id: focusHintTxt
                                    anchors.centerIn: parent
                                    text: "↵ Focus"
                                    font.family: Theme.fontMono
                                    font.pixelSize: 11
                                    font.bold: true
                                    color: "#ffffff"
                                }
                            }
                        }

                        // Collapsed Side Slice Badge
                        ColumnLayout {
                            visible: !isSelected
                            anchors.bottom: parent.bottom
                            anchors.horizontalCenter: parent.horizontalCenter
                            anchors.bottomMargin: 12
                            spacing: 4
                            Text {
                                Layout.alignment: Qt.AlignHCenter
                                text: modelData.glyph || "🪟"
                                font.pixelSize: 16
                            }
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
                            id: sliceHover
                            anchors.fill: parent
                            z: -1
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                if (isSelected) {
                                    switcherWindow.jumpToSelected();
                                } else {
                                    switcherWindow.selectedIndex = index;
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
