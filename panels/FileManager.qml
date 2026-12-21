import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import Quickshell
import Quickshell.Wayland
import "../theme"
import "../services"
import "../components"

PanelWindow {
    id: fmWin

    property real slideProgress: 0.0
    property bool keepMounted: false
    property int selectedIndex: 0
    property bool creatingFolder: false
    property bool renamingItem: false
    property string filterText: ""

    visible: ShellState.fileManagerOpen || keepMounted
    color: "transparent"

    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }

    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.namespace: "quickshell:filemanager"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: ShellState.fileManagerOpen ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

    readonly property var filteredItems: {
        const list = FileManagerService.items || [];
        const q = filterText.trim().toLowerCase();
        if (!q) return list;
        return list.filter(it => (it.name || "").toLowerCase().includes(q));
    }

    readonly property var selectedItem: {
        if (selectedIndex < 0 || selectedIndex >= filteredItems.length) return null;
        return filteredItems[selectedIndex];
    }

    function shortPath(p) {
        const h = FileManagerService.homeDir;
        if (h && p.startsWith(h)) return "~" + p.slice(h.length);
        return p;
    }

    function iconForKind(kind) {
        if (kind === "dir") return "folder";
        if (kind === "image") return "image";
        if (kind === "video") return "play";
        if (kind === "audio") return "music";
        if (kind === "code") return "code";
        if (kind === "archive") return "layers";
        return "file-text";
    }

    function colorForKind(kind) {
        if (kind === "dir") return Theme.accentSky;
        if (kind === "image") return Theme.accentViolet;
        if (kind === "video") return Theme.accentRose;
        if (kind === "audio") return Theme.accentAmber;
        if (kind === "code") return Theme.accentEmerald;
        if (kind === "archive") return Theme.accentCyan;
        return Theme.textSecondary;
    }

    function gitColor(st) {
        if (st === "M" || st === "dirty") return Theme.accentAmber;
        if (st === "A" || st === "?") return Theme.accentEmerald;
        if (st === "D") return Theme.accentRose;
        if (st === "R") return Theme.accentCyan;
        return Theme.textMuted;
    }

    function gitLabel(st) {
        if (st === "dirty") return "•";
        return st || "";
    }

    function activateSelected() {
        const it = fmWin.selectedItem;
        if (!it) return;
        if (it.is_dir) {
            filterText = "";
            selectedIndex = 0;
            FileManagerService.navigate(it.path);
        } else {
            FileManagerService.openExternal(it.path);
        }
    }

    function ensureVisible() {
        if (FileManagerService.viewMode === "list") {
            listView.positionViewAtIndex(selectedIndex, ListView.Contain);
        } else {
            gridView.positionViewAtIndex(selectedIndex, GridView.Contain);
        }
    }

    function syncPreview() {
        if (FileManagerService.previewOpen && fmWin.selectedItem) {
            FileManagerService.requestPreview(fmWin.selectedItem.path);
        }
    }

    onSelectedIndexChanged: ensureVisible()
    onSelectedItemChanged: syncPreview()

    onFilteredItemsChanged: {
        if (selectedIndex >= filteredItems.length) {
            selectedIndex = filteredItems.length > 0 ? 0 : -1;
        }
        Qt.callLater(fmWin.syncPreview);
    }

    Connections {
        target: ShellState
        function onFileManagerOpenChanged() {
            if (ShellState.fileManagerOpen) {
                fmWin.keepMounted = true;
                fmCloseAnim.stop();
                fmOpenAnim.restart();
                FileManagerService.refresh();
                Qt.callLater(() => {
                    fmWin.syncPreview();
                    keyScope.forceActiveFocus();
                });
            } else {
                fmWin.creatingFolder = false;
                fmWin.renamingItem = false;
                fmOpenAnim.stop();
                fmCloseAnim.restart();
            }
        }
    }

    NumberAnimation {
        id: fmOpenAnim
        target: fmWin
        property: "slideProgress"
        to: 1.0
        duration: 240
        easing.type: Easing.OutCubic
    }

    NumberAnimation {
        id: fmCloseAnim
        target: fmWin
        property: "slideProgress"
        to: 0.0
        duration: 180
        easing.type: Easing.InCubic
        onFinished: {
            if (!ShellState.fileManagerOpen) fmWin.keepMounted = false;
        }
    }

    MouseArea {
        anchors.fill: parent
        onClicked: ShellState.fileManagerOpen = false
        Rectangle {
            anchors.fill: parent
            color: "#000000"
            opacity: 0.34 * fmWin.slideProgress
        }
    }

    // Left-Side Slide-In Smart Drawer (widens cleanly for side-by-side preview)
    Rectangle {
        id: drawer
        readonly property real targetW: Math.min(fmWin.width - 32, (FileManagerService.previewOpen && fmWin.selectedItem) ? 840 : 560)
        readonly property real p: fmWin.slideProgress

        readonly property bool fmLight: fmGlass.effectiveLightBackdrop
        readonly property color fmText: fmLight ? "#0F172A" : Theme.textPrimary
        readonly property color fmSub: fmLight ? "#1E293B" : Theme.textSecondary
        readonly property color fmMuted: fmLight ? "#334155" : Theme.textMuted
        readonly property color fmCard: fmLight ? Qt.rgba(0.06, 0.09, 0.16, 0.07) : Qt.rgba(1, 1, 1, 0.05)
        readonly property color fmWell: fmLight ? Qt.rgba(0.06, 0.09, 0.16, 0.05) : Qt.rgba(0, 0, 0, 0.24)
        readonly property color fmHover: fmLight ? Qt.rgba(0.06, 0.09, 0.16, 0.13) : Qt.rgba(1, 1, 1, 0.09)
        readonly property color fmBorder: fmLight ? Qt.rgba(0.06, 0.09, 0.16, 0.18) : Theme.borderDim
        function fmAccent(c) { return fmLight ? Qt.darker(c, 2.15) : c; }

        width: targetW
        Behavior on width { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }

        anchors.top: parent.top
        anchors.topMargin: 56
        anchors.bottom: parent.bottom
        anchors.bottomMargin: 16
        anchors.left: parent.left
        anchors.leftMargin: 16 - (1.0 - p) * (targetW + 32)
        radius: ShellState.materialEnabled ? 26 : 20
        opacity: Math.min(1.0, p * 1.4)
        clip: true

        color: ShellState.glassEnabled
            ? (ShellState.materialEnabled ? "transparent" : (ShellState.appleGlassEnabled ? "transparent" : Qt.rgba(Theme.bgModal.r, Theme.bgModal.g, Theme.bgModal.b, 0.72)))
            : Theme.bgModal
        border.color: ShellState.glassEnabled ? "transparent" : Theme.borderGlow
        border.width: ShellState.glassEnabled ? 0 : 1

        LiquidGlassSurface {
            id: fmGlass
            radius: drawer.radius
            visible: ShellState.glassEnabled
            popupSurface: true
            textProtection: true
            accentColor: Theme.accentSky
            showShadow: true
        }

        MouseArea { anchors.fill: parent }

        FocusScope {
            id: keyScope
            anchors.fill: parent
            focus: ShellState.fileManagerOpen

            Keys.onEscapePressed: {
                if (fmWin.creatingFolder || fmWin.renamingItem) {
                    fmWin.creatingFolder = false;
                    fmWin.renamingItem = false;
                } else if (filterInput.text.length > 0) {
                    fmWin.filterText = "";
                } else if (FileManagerService.previewOpen) {
                    FileManagerService.previewOpen = false;
                } else {
                    ShellState.fileManagerOpen = false;
                }
            }
            Keys.onUpPressed: {
                if (fmWin.filteredItems.length > 0) {
                    const step = FileManagerService.viewMode === "grid" ? 4 : 1;
                    fmWin.selectedIndex = Math.max(0, fmWin.selectedIndex - step);
                }
            }
            Keys.onDownPressed: {
                if (fmWin.filteredItems.length > 0) {
                    const step = FileManagerService.viewMode === "grid" ? 4 : 1;
                    fmWin.selectedIndex = Math.min(fmWin.filteredItems.length - 1, fmWin.selectedIndex + step);
                }
            }
            Keys.onLeftPressed: {
                if (!filterInput.activeFocus && FileManagerService.viewMode === "grid") {
                    fmWin.selectedIndex = Math.max(0, fmWin.selectedIndex - 1);
                }
            }
            Keys.onRightPressed: {
                if (!filterInput.activeFocus && FileManagerService.viewMode === "grid") {
                    fmWin.selectedIndex = Math.min(fmWin.filteredItems.length - 1, fmWin.selectedIndex + 1);
                }
            }
            Keys.onReturnPressed: {
                if (!fmWin.creatingFolder && !fmWin.renamingItem) fmWin.activateSelected();
            }
            Keys.onPressed: event => {
                if (filterInput.activeFocus || fmWin.creatingFolder || fmWin.renamingItem) return;
                if (event.key === Qt.Key_Backspace) {
                    fmWin.filterText = "";
                    fmWin.selectedIndex = 0;
                    FileManagerService.goUp();
                    event.accepted = true;
                } else if (event.key === Qt.Key_Slash) {
                    filterInput.forceActiveFocus();
                    event.accepted = true;
                } else if (event.key === Qt.Key_Space) {
                    FileManagerService.previewOpen = !FileManagerService.previewOpen;
                    if (FileManagerService.previewOpen && fmWin.selectedItem) {
                        FileManagerService.requestPreview(fmWin.selectedItem.path);
                    }
                    event.accepted = true;
                } else if (event.key === Qt.Key_Delete && fmWin.selectedItem) {
                    FileManagerService.trashItem(fmWin.selectedItem.path);
                    event.accepted = true;
                } else if (event.key === Qt.Key_F2 && fmWin.selectedItem) {
                    fmWin.renamingItem = true;
                    inlineInput.text = fmWin.selectedItem.name;
                    Qt.callLater(() => inlineInput.forceActiveFocus());
                    event.accepted = true;
                } else if ((event.modifiers & Qt.ControlModifier) && event.key === Qt.Key_C && fmWin.selectedItem) {
                    FileManagerService.setClip(fmWin.selectedItem.path, "copy");
                    event.accepted = true;
                } else if ((event.modifiers & Qt.ControlModifier) && event.key === Qt.Key_X && fmWin.selectedItem) {
                    FileManagerService.setClip(fmWin.selectedItem.path, "move");
                    event.accepted = true;
                } else if ((event.modifiers & Qt.ControlModifier) && event.key === Qt.Key_V) {
                    FileManagerService.pasteHere();
                    event.accepted = true;
                }
            }

            ColumnLayout {
                anchors.fill: parent
                anchors.margins: 16
                spacing: 11

                // ── Top Header: Icon + Path + Git Branch Pill + View Switch ──
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 10

                    Item {
                        width: 30
                        height: 30
                        MaterialShape {
                            anchors.fill: parent
                            visible: ShellState.materialEnabled
                            shapeType: "cookie8"
                            fillColor: Theme.m3PrimaryContainer
                        }
                        Rectangle {
                            anchors.fill: parent
                            radius: 9
                            visible: !ShellState.materialEnabled
                            color: Qt.rgba(Theme.accentSky.r, Theme.accentSky.g, Theme.accentSky.b, 0.16)
                            border.color: Qt.rgba(Theme.accentSky.r, Theme.accentSky.g, Theme.accentSky.b, 0.35)
                            border.width: 1
                        }
                        Icon {
                            anchors.centerIn: parent
                            name: "folder"
                            size: 14
                            color: ShellState.materialEnabled ? Theme.m3OnPrimaryContainer : drawer.fmAccent(Theme.accentSky)
                        }
                    }

                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 1

                        RowLayout {
                            spacing: 6
                            Text {
                                text: "EXPLORER"
                                font.family: Theme.fontMono
                                font.pixelSize: 10
                                font.bold: true
                                color: drawer.fmMuted
                            }

                            // Live Git Branch Pill
                            Rectangle {
                                visible: FileManagerService.gitBranch.length > 0
                                height: 18
                                radius: 9
                                implicitWidth: gitRow.implicitWidth + 12
                                color: FileManagerService.gitDirty > 0
                                    ? Qt.rgba(Theme.accentAmber.r, Theme.accentAmber.g, Theme.accentAmber.b, drawer.fmLight ? 0.18 : 0.16)
                                    : Qt.rgba(Theme.accentEmerald.r, Theme.accentEmerald.g, Theme.accentEmerald.b, drawer.fmLight ? 0.18 : 0.16)
                                border.color: drawer.fmAccent(FileManagerService.gitDirty > 0 ? Theme.accentAmber : Theme.accentEmerald)
                                border.width: 1

                                RowLayout {
                                    id: gitRow
                                    anchors.centerIn: parent
                                    spacing: 4
                                    Text {
                                        text: "⎇ " + FileManagerService.gitBranch
                                        font.family: Theme.fontMono
                                        font.pixelSize: 9
                                        font.bold: true
                                        color: drawer.fmAccent(FileManagerService.gitDirty > 0 ? Theme.accentAmber : Theme.accentEmerald)
                                    }
                                    Text {
                                        visible: FileManagerService.gitDirty > 0
                                        text: "• " + FileManagerService.gitDirty
                                        font.family: Theme.fontMono
                                        font.pixelSize: 9
                                        font.bold: true
                                        color: drawer.fmAccent(Theme.accentAmber)
                                    }
                                }
                            }
                        }

                        Text {
                            Layout.fillWidth: true
                            text: fmWin.shortPath(FileManagerService.currentPath)
                            font.family: Theme.fontMono
                            font.pixelSize: 11
                            font.bold: true
                            color: drawer.fmText
                            elide: Text.ElideMiddle
                        }
                    }

                    // List / Grid Switch
                    Rectangle {
                        height: 28
                        width: 72
                        radius: 14
                        color: drawer.fmCard
                        border.color: drawer.fmBorder
                        border.width: ShellState.materialEnabled ? 0 : 1

                        RowLayout {
                            anchors.fill: parent
                            anchors.margins: 2
                            spacing: 2

                            Rectangle {
                                Layout.fillWidth: true; Layout.fillHeight: true; radius: 12
                                color: FileManagerService.viewMode === "list"
                                    ? (ShellState.materialEnabled ? Theme.m3PrimaryContainer : Qt.rgba(Theme.accentSky.r, Theme.accentSky.g, Theme.accentSky.b, 0.25))
                                    : "transparent"
                                Text {
                                    anchors.centerIn: parent; text: "☰"; font.pixelSize: 11
                                    color: FileManagerService.viewMode === "list" ? (ShellState.materialEnabled ? Theme.m3OnPrimaryContainer : drawer.fmAccent(Theme.accentSky)) : drawer.fmMuted
                                }
                                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: FileManagerService.viewMode = "list" }
                            }
                            Rectangle {
                                Layout.fillWidth: true; Layout.fillHeight: true; radius: 12
                                color: FileManagerService.viewMode === "grid"
                                    ? (ShellState.materialEnabled ? Theme.m3PrimaryContainer : Qt.rgba(Theme.accentSky.r, Theme.accentSky.g, Theme.accentSky.b, 0.25))
                                    : "transparent"
                                Text {
                                    anchors.centerIn: parent; text: "⊞"; font.pixelSize: 12
                                    color: FileManagerService.viewMode === "grid" ? (ShellState.materialEnabled ? Theme.m3OnPrimaryContainer : drawer.fmAccent(Theme.accentSky)) : drawer.fmMuted
                                }
                                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: FileManagerService.viewMode = "grid" }
                            }
                        }
                    }

                    // Close Button
                    Rectangle {
                        width: 28; height: 28; radius: 14
                        color: closeM.containsMouse ? drawer.fmHover : drawer.fmCard
                        border.color: drawer.fmBorder; border.width: ShellState.materialEnabled ? 0 : 1
                        Icon { anchors.centerIn: parent; name: "x"; size: 12; color: drawer.fmSub }
                        MouseArea { id: closeM; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: ShellState.fileManagerOpen = false }
                    }
                }

                // ── Bookmarks Strip ──────────────────────────────────────────
                Flickable {
                    Layout.fillWidth: true
                    implicitHeight: 26
                    contentWidth: bmRow.implicitWidth
                    clip: true
                    boundsBehavior: Flickable.StopAtBounds

                    Row {
                        id: bmRow
                        spacing: 6
                        Repeater {
                            model: FileManagerService.bookmarks
                            delegate: Rectangle {
                                required property var modelData
                                readonly property bool isCur: FileManagerService.currentPath === modelData.path
                                height: 24; radius: 12
                                implicitWidth: bmItemRow.implicitWidth + 14
                                color: isCur
                                    ? (ShellState.materialEnabled ? Theme.m3SecondaryContainer : Qt.rgba(Theme.accentSky.r, Theme.accentSky.g, Theme.accentSky.b, 0.20))
                                    : (bmMouse.containsMouse ? drawer.fmHover : drawer.fmCard)
                                border.color: isCur ? drawer.fmAccent(Theme.accentSky) : drawer.fmBorder
                                border.width: ShellState.materialEnabled ? 0 : 1

                                RowLayout {
                                    id: bmItemRow
                                    anchors.centerIn: parent
                                    spacing: 4
                                    Icon {
                                        name: modelData.icon; size: 10
                                        color: isCur ? (ShellState.materialEnabled ? Theme.m3OnSecondaryContainer : drawer.fmAccent(Theme.accentSky)) : drawer.fmMuted
                                    }
                                    Text {
                                        text: modelData.label
                                        font.family: Theme.fontFamily; font.pixelSize: 10; font.bold: isCur
                                        color: isCur ? (ShellState.materialEnabled ? Theme.m3OnSecondaryContainer : drawer.fmText) : drawer.fmSub
                                    }
                                }
                                MouseArea {
                                    id: bmMouse; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                    onClicked: { fmWin.filterText = ""; fmWin.selectedIndex = 0; FileManagerService.navigate(modelData.path); }
                                }
                            }
                        }
                    }
                }

                // ── Rich Git Repo Summary Strip (when inside a git repo) ────
                Rectangle {
                    visible: !!(FileManagerService.gitInfo && FileManagerService.gitInfo.is_repo)
                    Layout.fillWidth: true
                    implicitHeight: gitCardCol.implicitHeight + 14
                    radius: ShellState.materialEnabled ? 14 : 10
                    color: drawer.fmCard
                    border.color: FileManagerService.gitDirty > 0
                        ? Qt.rgba(Theme.accentAmber.r, Theme.accentAmber.g, Theme.accentAmber.b, drawer.fmLight ? 0.35 : 0.28)
                        : Qt.rgba(Theme.accentEmerald.r, Theme.accentEmerald.g, Theme.accentEmerald.b, drawer.fmLight ? 0.35 : 0.25)
                    border.width: ShellState.materialEnabled ? 0 : 1

                    ColumnLayout {
                        id: gitCardCol
                        anchors.fill: parent
                        anchors.leftMargin: 10; anchors.rightMargin: 10
                        anchors.topMargin: 7; anchors.bottomMargin: 7
                        spacing: 4

                        // Row 1: branch • ahead/behind • +added/-deleted • counts
                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 6

                            Text {
                                readonly property var g: FileManagerService.gitInfo
                                text: "⎇ " + (g.branch || "detached")
                                font.family: Theme.fontMono; font.pixelSize: 10; font.bold: true
                                color: drawer.fmAccent(g.dirty > 0 ? Theme.accentAmber : Theme.accentEmerald)
                            }

                            Text {
                                readonly property var g: FileManagerService.gitInfo
                                visible: (g.ahead || 0) > 0 || (g.behind || 0) > 0
                                text: `↑${g.ahead || 0} ↓${g.behind || 0}`
                                font.family: Theme.fontMono; font.pixelSize: 9; font.bold: true
                                color: drawer.fmAccent(Theme.accentSky)
                            }

                            Rectangle {
                                width: 1; height: 10; color: drawer.fmBorder; opacity: 0.6
                                visible: (FileManagerService.gitInfo.added || 0) > 0 || (FileManagerService.gitInfo.deleted || 0) > 0
                            }

                            Text {
                                visible: (FileManagerService.gitInfo.added || 0) > 0
                                text: "+" + (FileManagerService.gitInfo.added || 0)
                                font.family: Theme.fontMono; font.pixelSize: 9; font.bold: true
                                color: drawer.fmAccent(Theme.accentEmerald)
                            }
                            Text {
                                visible: (FileManagerService.gitInfo.deleted || 0) > 0
                                text: "-" + (FileManagerService.gitInfo.deleted || 0)
                                font.family: Theme.fontMono; font.pixelSize: 9; font.bold: true
                                color: drawer.fmAccent(Theme.accentRose)
                            }

                            Item { Layout.fillWidth: true }

                            Text {
                                visible: (FileManagerService.gitInfo.staged || 0) > 0
                                text: `${FileManagerService.gitInfo.staged} stg`
                                font.family: Theme.fontMono; font.pixelSize: 9
                                color: drawer.fmAccent(Theme.accentEmerald)
                            }
                            Text {
                                visible: (FileManagerService.gitInfo.modified || 0) > 0
                                text: `${FileManagerService.gitInfo.modified} mod`
                                font.family: Theme.fontMono; font.pixelSize: 9
                                color: drawer.fmAccent(Theme.accentAmber)
                            }
                            Text {
                                visible: (FileManagerService.gitInfo.untracked || 0) > 0
                                text: `${FileManagerService.gitInfo.untracked} new`
                                font.family: Theme.fontMono; font.pixelSize: 9
                                color: drawer.fmAccent(Theme.accentCyan)
                            }
                            Text {
                                visible: (FileManagerService.gitInfo.dirty || 0) === 0
                                text: "CLEAN"
                                font.family: Theme.fontMono; font.pixelSize: 9; font.bold: true
                                color: drawer.fmAccent(Theme.accentEmerald)
                            }
                        }

                        // Row 2: Last commit hash + message + relative time
                        RowLayout {
                            Layout.fillWidth: true
                            visible: (FileManagerService.gitInfo.last_hash || "").length > 0
                            spacing: 6

                            Text {
                                text: FileManagerService.gitInfo.last_hash || ""
                                font.family: Theme.fontMono; font.pixelSize: 9; font.bold: true
                                color: drawer.fmAccent(Theme.accentViolet)
                            }
                            Text {
                                Layout.fillWidth: true
                                text: FileManagerService.gitInfo.last_msg || ""
                                font.family: Theme.fontFamily; font.pixelSize: 10
                                color: drawer.fmSub
                                elide: Text.ElideRight
                            }
                            Text {
                                text: FileManagerService.gitInfo.last_time || ""
                                font.family: Theme.fontMono; font.pixelSize: 9
                                color: drawer.fmMuted
                            }
                        }
                    }
                }

                // ── Filter & Utility Controls ────────────────────────────────
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 6

                    Rectangle {
                        width: 30; height: 32; radius: 10
                        color: upM.containsMouse ? drawer.fmHover : drawer.fmCard
                        border.color: drawer.fmBorder; border.width: ShellState.materialEnabled ? 0 : 1
                        Icon { anchors.centerIn: parent; name: "chevron-left"; size: 13; color: drawer.fmSub }
                        MouseArea { id: upM; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: { fmWin.filterText = ""; fmWin.selectedIndex = 0; FileManagerService.goUp(); } }
                    }

                    Rectangle {
                        Layout.fillWidth: true; height: 32
                        radius: ShellState.materialEnabled ? 16 : 10
                        color: drawer.fmCard
                        border.color: filterInput.activeFocus ? drawer.fmAccent(Theme.accentSky) : drawer.fmBorder
                        border.width: ShellState.materialEnabled ? 0 : 1
                        RowLayout {
                            anchors.fill: parent; anchors.leftMargin: 10; anchors.rightMargin: 8; spacing: 6
                            Icon { name: "search"; size: 12; color: drawer.fmMuted }
                            TextInput {
                                id: filterInput; Layout.fillWidth: true
                                font.family: Theme.fontFamily; font.pixelSize: 12; color: drawer.fmText
                                text: fmWin.filterText
                                onTextChanged: { fmWin.filterText = text; fmWin.selectedIndex = 0; }
                                Text {
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: "Filter folder…  (press / )"
                                    font.family: Theme.fontFamily; font.pixelSize: 11; color: drawer.fmMuted
                                    visible: filterInput.text.length === 0
                                }
                            }
                        }
                    }

                    Rectangle {
                        height: 32; implicitWidth: 34; radius: 10
                        color: FileManagerService.showHidden ? Qt.rgba(Theme.accentViolet.r, Theme.accentViolet.g, Theme.accentViolet.b, 0.22) : drawer.fmCard
                        border.color: FileManagerService.showHidden ? drawer.fmAccent(Theme.accentViolet) : drawer.fmBorder
                        border.width: ShellState.materialEnabled ? 0 : 1
                        Text { anchors.centerIn: parent; text: ".*"; font.family: Theme.fontMono; font.pixelSize: 10; font.bold: true; color: FileManagerService.showHidden ? drawer.fmAccent(Theme.accentViolet) : drawer.fmMuted }
                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: FileManagerService.toggleHidden() }
                    }

                    Rectangle {
                        height: 32; implicitWidth: 48; radius: 10
                        color: drawer.fmCard; border.color: drawer.fmBorder; border.width: ShellState.materialEnabled ? 0 : 1
                        Text { anchors.centerIn: parent; text: FileManagerService.sortBy.toUpperCase(); font.family: Theme.fontMono; font.pixelSize: 9; font.bold: true; color: drawer.fmSub }
                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: FileManagerService.cycleSort() }
                    }

                    Rectangle {
                        width: 32; height: 32; radius: 10
                        color: nfM.containsMouse ? drawer.fmHover : drawer.fmCard
                        border.color: drawer.fmBorder; border.width: ShellState.materialEnabled ? 0 : 1
                        Icon { anchors.centerIn: parent; name: "plus"; size: 13; color: drawer.fmAccent(Theme.accentEmerald) }
                        MouseArea {
                            id: nfM; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                            onClicked: { fmWin.renamingItem = false; fmWin.creatingFolder = true; inlineInput.text = ""; Qt.callLater(() => inlineInput.forceActiveFocus()); }
                        }
                    }

                    // Side-by-Side Preview Inspector Toggle
                    Rectangle {
                        width: 32; height: 32; radius: 10
                        color: FileManagerService.previewOpen ? Qt.rgba(Theme.accentCyan.r, Theme.accentCyan.g, Theme.accentCyan.b, 0.24) : drawer.fmCard
                        border.color: FileManagerService.previewOpen ? drawer.fmAccent(Theme.accentCyan) : drawer.fmBorder
                        border.width: ShellState.materialEnabled ? 0 : 1
                        Icon { anchors.centerIn: parent; name: "image"; size: 13; color: FileManagerService.previewOpen ? drawer.fmAccent(Theme.accentCyan) : drawer.fmSub }
                        MouseArea {
                            anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                FileManagerService.previewOpen = !FileManagerService.previewOpen;
                                if (FileManagerService.previewOpen && fmWin.selectedItem) FileManagerService.requestPreview(fmWin.selectedItem.path);
                            }
                        }
                    }
                }

                // ── Inline New Folder / Rename Bar ───────────────────────────
                Rectangle {
                    visible: fmWin.creatingFolder || fmWin.renamingItem
                    Layout.fillWidth: true; height: 36; radius: 10
                    color: drawer.fmCard
                    border.color: drawer.fmAccent(Theme.accentEmerald); border.width: 1
                    RowLayout {
                        anchors.fill: parent; anchors.leftMargin: 12; anchors.rightMargin: 10; spacing: 8
                        Text {
                            text: fmWin.creatingFolder ? "NEW FOLDER" : "RENAME"
                            font.family: Theme.fontMono; font.pixelSize: 9; font.bold: true
                            color: drawer.fmAccent(Theme.accentEmerald)
                        }
                        TextInput {
                            id: inlineInput; Layout.fillWidth: true
                            font.family: Theme.fontFamily; font.pixelSize: 12; color: drawer.fmText
                            Keys.onEscapePressed: { fmWin.creatingFolder = false; fmWin.renamingItem = false; keyScope.forceActiveFocus(); }
                            Keys.onReturnPressed: {
                                if (fmWin.creatingFolder) FileManagerService.mkdir(text);
                                else if (fmWin.renamingItem && fmWin.selectedItem) FileManagerService.renameItem(fmWin.selectedItem.path, text);
                                fmWin.creatingFolder = false; fmWin.renamingItem = false; keyScope.forceActiveFocus();
                            }
                        }
                    }
                }

                // ── Split Body: File Browser + Side-by-Side QuickLook Pane ───
                RowLayout {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    spacing: 10

                    // LEFT: List / Grid File Well
                    Rectangle {
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        radius: ShellState.materialEnabled ? 18 : 14
                        color: drawer.fmWell
                        border.color: drawer.fmBorder
                        border.width: ShellState.materialEnabled ? 0 : 1
                        clip: true

                        ListView {
                            id: listView
                            visible: FileManagerService.viewMode === "list"
                            anchors.fill: parent
                            anchors.margins: 6
                            spacing: 3
                            model: fmWin.filteredItems
                            clip: true

                            delegate: Rectangle {
                                required property var modelData
                                required property int index
                                readonly property bool isSel: fmWin.selectedIndex === index
                                readonly property color kCol: fmWin.colorForKind(modelData.kind)
                                readonly property bool hasGit: (modelData.git_status || "").length > 0

                                width: listView.width
                                height: 40
                                radius: ShellState.materialEnabled ? 12 : 9
                                color: isSel
                                    ? (ShellState.materialEnabled ? Theme.m3PrimaryContainer : Qt.rgba(kCol.r, kCol.g, kCol.b, drawer.fmLight ? 0.18 : 0.16))
                                    : (rowM.containsMouse ? drawer.fmHover : "transparent")
                                border.color: (isSel && !ShellState.materialEnabled) ? Qt.rgba(kCol.r, kCol.g, kCol.b, 0.50) : "transparent"
                                border.width: 1

                                RowLayout {
                                    anchors.fill: parent
                                    anchors.leftMargin: 8; anchors.rightMargin: 10
                                    spacing: 10

                                    // Colored icon tile
                                    Rectangle {
                                        width: 26; height: 26; radius: 7
                                        color: (isSel && ShellState.materialEnabled)
                                            ? Qt.rgba(1, 1, 1, 0.16)
                                            : Qt.rgba(kCol.r, kCol.g, kCol.b, drawer.fmLight ? 0.16 : 0.14)
                                        Icon {
                                            anchors.centerIn: parent
                                            name: fmWin.iconForKind(modelData.kind)
                                            size: 13
                                            color: (isSel && ShellState.materialEnabled) ? Theme.m3OnPrimaryContainer : drawer.fmAccent(kCol)
                                        }
                                    }

                                    Text {
                                        Layout.fillWidth: true
                                        text: modelData.name
                                        font.family: Theme.fontFamily
                                        font.pixelSize: 12
                                        font.bold: modelData.is_dir || isSel
                                        color: (isSel && ShellState.materialEnabled)
                                            ? Theme.m3OnPrimaryContainer
                                            : (hasGit ? drawer.fmAccent(fmWin.gitColor(modelData.git_status)) : drawer.fmText)
                                        elide: Text.ElideMiddle
                                    }

                                    // Per-file Diff Line Counts (+N -N)
                                    RowLayout {
                                        visible: (modelData.git_add || 0) > 0 || (modelData.git_del || 0) > 0
                                        spacing: 3
                                        Text {
                                            visible: (modelData.git_add || 0) > 0
                                            text: "+" + modelData.git_add
                                            font.family: Theme.fontMono; font.pixelSize: 9; font.bold: true
                                            color: drawer.fmAccent(Theme.accentEmerald)
                                        }
                                        Text {
                                            visible: (modelData.git_del || 0) > 0
                                            text: "-" + modelData.git_del
                                            font.family: Theme.fontMono; font.pixelSize: 9; font.bold: true
                                            color: drawer.fmAccent(Theme.accentRose)
                                        }
                                    }

                                    // Git Status Badge
                                    Rectangle {
                                        visible: hasGit
                                        width: 18; height: 18; radius: 6
                                        color: Qt.rgba(fmWin.gitColor(modelData.git_status).r, fmWin.gitColor(modelData.git_status).g, fmWin.gitColor(modelData.git_status).b, 0.22)
                                        Text {
                                            anchors.centerIn: parent
                                            text: fmWin.gitLabel(modelData.git_status)
                                            font.family: Theme.fontMono
                                            font.pixelSize: 9
                                            font.bold: true
                                            color: drawer.fmAccent(fmWin.gitColor(modelData.git_status))
                                        }
                                    }

                                    Text {
                                        text: modelData.size_str
                                        font.family: Theme.fontMono; font.pixelSize: 10
                                        color: (isSel && ShellState.materialEnabled) ? Theme.m3OnPrimaryContainer : drawer.fmMuted
                                    }
                                    Text {
                                        text: modelData.mtime_str
                                        font.family: Theme.fontMono; font.pixelSize: 9
                                        color: (isSel && ShellState.materialEnabled) ? Theme.m3OnPrimaryContainer : drawer.fmMuted
                                        Layout.preferredWidth: 48
                                        horizontalAlignment: Text.AlignRight
                                    }
                                }

                                MouseArea {
                                    id: rowM; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                    onClicked: fmWin.selectedIndex = index
                                    onDoubleClicked: { fmWin.selectedIndex = index; fmWin.activateSelected(); }
                                }
                            }
                        }

                        GridView {
                            id: gridView
                            visible: FileManagerService.viewMode === "grid"
                            anchors.fill: parent; anchors.margins: 8
                            cellWidth: Math.floor(width / 4)
                            cellHeight: 104
                            model: fmWin.filteredItems
                            clip: true

                            delegate: Item {
                                required property var modelData
                                required property int index
                                readonly property bool isSel: fmWin.selectedIndex === index
                                readonly property color kCol: fmWin.colorForKind(modelData.kind)
                                readonly property bool hasGit: (modelData.git_status || "").length > 0
                                width: gridView.cellWidth; height: gridView.cellHeight

                                Rectangle {
                                    anchors.fill: parent; anchors.margins: 4
                                    radius: ShellState.materialEnabled ? 14 : 11
                                    color: isSel
                                        ? (ShellState.materialEnabled ? Theme.m3PrimaryContainer : Qt.rgba(kCol.r, kCol.g, kCol.b, drawer.fmLight ? 0.22 : 0.18))
                                        : (gM.containsMouse ? drawer.fmHover : drawer.fmCard)
                                    border.color: (isSel && !ShellState.materialEnabled) ? drawer.fmAccent(kCol) : "transparent"
                                    border.width: 1

                                    // Corner git dot
                                    Rectangle {
                                        visible: hasGit
                                        z: 5
                                        anchors.top: parent.top; anchors.right: parent.right
                                        anchors.topMargin: 6; anchors.rightMargin: 6
                                        width: 8; height: 8; radius: 4
                                        color: fmWin.gitColor(modelData.git_status)
                                    }

                                    ColumnLayout {
                                        anchors.fill: parent; anchors.margins: 7; spacing: 5
                                        Item {
                                            Layout.fillWidth: true; Layout.fillHeight: true
                                            Image {
                                                anchors.fill: parent
                                                visible: modelData.kind === "image"
                                                source: modelData.kind === "image" ? ("file://" + modelData.path) : ""
                                                fillMode: Image.PreserveAspectCrop
                                                asynchronous: true
                                                sourceSize.width: 140; sourceSize.height: 140
                                                clip: true
                                            }
                                            Icon {
                                                anchors.centerIn: parent
                                                visible: modelData.kind !== "image"
                                                name: fmWin.iconForKind(modelData.kind)
                                                size: 26
                                                color: (isSel && ShellState.materialEnabled) ? Theme.m3OnPrimaryContainer : drawer.fmAccent(kCol)
                                            }
                                        }
                                        Text {
                                            Layout.fillWidth: true
                                            text: modelData.name
                                            font.family: Theme.fontFamily; font.pixelSize: 10; font.bold: modelData.is_dir
                                            color: (isSel && ShellState.materialEnabled) ? Theme.m3OnPrimaryContainer : drawer.fmText
                                            horizontalAlignment: Text.AlignHCenter
                                            elide: Text.ElideMiddle; maximumLineCount: 1
                                        }
                                    }

                                    MouseArea {
                                        id: gM; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                        onClicked: fmWin.selectedIndex = index
                                        onDoubleClicked: { fmWin.selectedIndex = index; fmWin.activateSelected(); }
                                    }
                                }
                            }
                        }

                        Text {
                            anchors.centerIn: parent
                            visible: fmWin.filteredItems.length === 0 && !FileManagerService.loading
                            text: FileManagerService.errorText || "Empty folder"
                            font.family: Theme.fontMono; font.pixelSize: 11; color: drawer.fmMuted
                        }
                    }

                    // RIGHT: Smart Side-by-Side QuickLook Inspector Pane
                    Rectangle {
                        visible: FileManagerService.previewOpen && fmWin.selectedItem !== null
                        Layout.preferredWidth: 274
                        Layout.fillHeight: true
                        radius: ShellState.materialEnabled ? 18 : 14
                        color: drawer.fmWell
                        border.color: drawer.fmBorder
                        border.width: ShellState.materialEnabled ? 0 : 1
                        clip: true

                        ColumnLayout {
                            anchors.fill: parent
                            anchors.margins: 12
                            spacing: 10

                            // Preview Header
                            ColumnLayout {
                                Layout.fillWidth: true
                                spacing: 3

                                RowLayout {
                                    Layout.fillWidth: true
                                    spacing: 6
                                    Rectangle {
                                        height: 18; radius: 6
                                        implicitWidth: kindBadge.implicitWidth + 10
                                        color: Qt.rgba(fmWin.colorForKind(fmWin.selectedItem ? fmWin.selectedItem.kind : "file").r, fmWin.colorForKind(fmWin.selectedItem ? fmWin.selectedItem.kind : "file").g, fmWin.colorForKind(fmWin.selectedItem ? fmWin.selectedItem.kind : "file").b, 0.20)
                                        Text {
                                            id: kindBadge; anchors.centerIn: parent
                                            text: (FileManagerService.previewData.ext || (fmWin.selectedItem ? fmWin.selectedItem.kind : "")).toUpperCase()
                                            font.family: Theme.fontMono; font.pixelSize: 8; font.bold: true
                                            color: drawer.fmAccent(fmWin.colorForKind(fmWin.selectedItem ? fmWin.selectedItem.kind : "file"))
                                        }
                                    }
                                    Rectangle {
                                        visible: fmWin.selectedItem !== null && (fmWin.selectedItem.git_status || "").length > 0
                                        height: 18; radius: 6
                                        implicitWidth: pvGitTxt.implicitWidth + 10
                                        color: Qt.rgba(fmWin.gitColor(fmWin.selectedItem ? fmWin.selectedItem.git_status : "").r, fmWin.gitColor(fmWin.selectedItem ? fmWin.selectedItem.git_status : "").g, fmWin.gitColor(fmWin.selectedItem ? fmWin.selectedItem.git_status : "").b, 0.22)
                                        Text {
                                            id: pvGitTxt; anchors.centerIn: parent
                                            text: "GIT " + fmWin.gitLabel(fmWin.selectedItem ? fmWin.selectedItem.git_status : "")
                                            font.family: Theme.fontMono; font.pixelSize: 8; font.bold: true
                                            color: drawer.fmAccent(fmWin.gitColor(fmWin.selectedItem ? fmWin.selectedItem.git_status : ""))
                                        }
                                    }
                                    Item { Layout.fillWidth: true }
                                }

                                Text {
                                    Layout.fillWidth: true
                                    text: fmWin.selectedItem ? fmWin.selectedItem.name : ""
                                    font.family: Theme.fontFamily; font.pixelSize: 13; font.bold: true
                                    color: drawer.fmText; elide: Text.ElideMiddle
                                }

                                Text {
                                    Layout.fillWidth: true
                                    readonly property string metaLine: {
                                        const d = FileManagerService.previewData;
                                        const parts = [];
                                        if (d.size_str) parts.push(d.size_str);
                                        if (d.mtime_str) parts.push(d.mtime_str);
                                        if (d.kind === "text" && d.line_count > 0) parts.push(d.line_count + " lines");
                                        return parts.join("  •  ");
                                    }
                                    text: metaLine
                                    font.family: Theme.fontMono; font.pixelSize: 9; color: drawer.fmMuted
                                }
                            }

                            // Divider
                            Rectangle { Layout.fillWidth: true; height: 1; color: drawer.fmBorder; opacity: 0.6 }

                            // Preview Content Stage
                            Item {
                                Layout.fillWidth: true
                                Layout.fillHeight: true

                                // Image preview with clean rounded framing
                                Rectangle {
                                    anchors.fill: parent
                                    visible: FileManagerService.previewData.kind === "image"
                                    radius: 10
                                    color: Qt.rgba(0, 0, 0, drawer.fmLight ? 0.08 : 0.25)
                                    clip: true
                                    Image {
                                        anchors.fill: parent; anchors.margins: 4
                                        source: FileManagerService.previewData.kind === "image" ? ("file://" + FileManagerService.previewData.path) : ""
                                        fillMode: Image.PreserveAspectFit
                                        asynchronous: true
                                    }
                                }

                                // Code / Text / Diff Viewer
                                Flickable {
                                    anchors.fill: parent
                                    visible: FileManagerService.previewData.kind === "text" || FileManagerService.previewData.kind === "diff"
                                    contentWidth: width
                                    contentHeight: prevTxt.implicitHeight + 12
                                    clip: true
                                    boundsBehavior: Flickable.StopAtBounds
                                    TextEdit {
                                        id: prevTxt
                                        width: parent.width
                                        readOnly: true
                                        selectByMouse: true
                                        text: FileManagerService.previewData.content || ""
                                        font.family: Theme.fontMono
                                        font.pixelSize: 10
                                        color: drawer.fmText
                                        wrapMode: TextEdit.WrapAnywhere
                                    }
                                }

                                // Folder / Binary Summary
                                ColumnLayout {
                                    anchors.centerIn: parent
                                    visible: FileManagerService.previewData.kind !== "image" && FileManagerService.previewData.kind !== "text" && FileManagerService.previewData.kind !== "diff"
                                    spacing: 8
                                    Icon {
                                        Layout.alignment: Qt.AlignHCenter
                                        name: fmWin.iconForKind(fmWin.selectedItem ? fmWin.selectedItem.kind : "file")
                                        size: 38
                                        color: drawer.fmAccent(fmWin.colorForKind(fmWin.selectedItem ? fmWin.selectedItem.kind : "file"))
                                    }
                                    Text {
                                        Layout.alignment: Qt.AlignHCenter
                                        text: FileManagerService.previewData.size_str || ""
                                        font.family: Theme.fontMono; font.pixelSize: 11; color: drawer.fmMuted
                                    }
                                }
                            }
                        }
                    }
                }

                // ── Bottom Action Bar ────────────────────────────────────────
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 6

                    Repeater {
                        model: [
                            { id: "open",   label: "Open",    show: fmWin.selectedItem !== null },
                            { id: "diff",   label: "Diff",    show: fmWin.selectedItem !== null && !fmWin.selectedItem.is_dir && ((fmWin.selectedItem.git_add || 0) > 0 || (fmWin.selectedItem.git_del || 0) > 0 || fmWin.selectedItem.git_status === "M") },
                            { id: "wp",     label: "Set WP",  show: fmWin.selectedItem !== null && fmWin.selectedItem.kind === "image" },
                            { id: "kitty",  label: "Kitty",   show: true },
                            { id: "copy",   label: "Path",    show: fmWin.selectedItem !== null },
                            { id: "paste",  label: "Paste",   show: FileManagerService.clipPath.length > 0 },
                            { id: "trash",  label: "Trash",   show: fmWin.selectedItem !== null }
                        ]
                        delegate: Rectangle {
                            required property var modelData
                            visible: modelData.show
                            height: 26; radius: 8
                            implicitWidth: actLbl.implicitWidth + 16
                            color: actM.containsMouse ? drawer.fmHover : drawer.fmCard
                            border.color: modelData.id === "trash" ? drawer.fmAccent(Theme.accentRose) : drawer.fmBorder
                            border.width: ShellState.materialEnabled ? 0 : 1
                            Text {
                                id: actLbl; anchors.centerIn: parent
                                text: modelData.label
                                font.family: Theme.fontMono; font.pixelSize: 10
                                font.bold: modelData.id === "wp" || modelData.id === "paste"
                                color: modelData.id === "trash" ? drawer.fmAccent(Theme.accentRose) : drawer.fmText
                            }
                            MouseArea {
                                id: actM; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    const it = fmWin.selectedItem;
                                    if (modelData.id === "open" && it) fmWin.activateSelected();
                                    else if (modelData.id === "diff" && it) FileManagerService.requestDiff(it.path);
                                    else if (modelData.id === "wp" && it) { WallpaperService.setWallpaper(it.path); FileManagerService.showToast("Wallpaper updated"); }
                                    else if (modelData.id === "kitty") FileManagerService.openInKitty(it && it.is_dir ? it.path : FileManagerService.currentPath);
                                    else if (modelData.id === "copy" && it) FileManagerService.copyPathToClipboard(it.path);
                                    else if (modelData.id === "paste") FileManagerService.pasteHere();
                                    else if (modelData.id === "trash" && it) FileManagerService.trashItem(it.path);
                                }
                            }
                        }
                    }

                    Item { Layout.fillWidth: true }

                    Text {
                        text: FileManagerService.toastText.length > 0
                            ? FileManagerService.toastText
                            : `${fmWin.filteredItems.length} items  •  Space Preview`
                        font.family: Theme.fontMono; font.pixelSize: 10
                        color: FileManagerService.toastText.length > 0 ? drawer.fmAccent(Theme.accentEmerald) : drawer.fmMuted
                    }
                }
            }
        }
    }
}
