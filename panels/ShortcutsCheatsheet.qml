import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import "../theme"
import "../services"
import "../components"

PanelWindow {
    id: root

    visible: ShellState.shortcutsOpen
    color: "transparent"

    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }

    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.namespace: "quickshell:shortcuts"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: ShellState.shortcutsOpen ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

    property string searchQuery: ""
    property var liveCategories: []
    property string freeKeysText: "H, S, U, Y, Z"

    readonly property string hyprLuaPath: Quickshell.env("HOME") + "/.config/hypr/hyprland.lua"

    FileView {
        id: hyprLuaView
        path: root.hyprLuaPath
        watchChanges: true
        onFileChanged: reload()
        onLoaded: root.parseHyprlandLua(text())
    }

    function prettifyAction(actionStr) {
        const s = actionStr.trim();
        // IPC calls
        const ipc = s.match(/ipc call (\w+)\s+(\w+)/);
        if (ipc) {
            const map = {
                "search:toggle": "App Search & Launcher",
                "omnibar:toggle": "Command Omnibar",
                "wallpaperTheme:toggle": "Wallpapers, Themes & Shaders",
                "displaySettings:toggle": "Display & Monitor Studio",
                "shortcuts:toggle": "Shortcuts Cheat Sheet",
                "antigravity:toggle": "Antigravity AI Panel",
                "clipboard:toggle": "Clipboard History",
                "docker:toggle": "Docker Manager",
                "runner:toggle": "Task Runner",
                "pie:toggle": "Radial Pie Menu",
                "windowSwitcher:toggle": "Window Switcher",
                "systemMonitor:toggle": "System Monitor",
                "liteMode:toggle": "Toggle Lite Mode",
                "session:toggle": "Session / Power Dialog"
            };
            const k = `${ipc[1]}:${ipc[2]}`;
            if (map[k]) return map[k];
            return `${ipc[1]} (${ipc[2]})`;
        }
        if (s.indexOf("scratchpad.sh") !== -1) return "Toggle Scratchpad Terminal";
        if (s.indexOf("launch-shell.sh") !== -1) return "Reload Quickshell";
        if (s.indexOf("grim") !== -1 && s.indexOf("wl-copy") !== -1) return "Region Screenshot → Clipboard";
        if (s.indexOf("grim") !== -1 && s.indexOf("slurp") !== -1) return "Region Screenshot → ~/Pictures";
        if (s.indexOf("grim") !== -1) return "Full Screenshot → ~/Pictures";
        if (s.indexOf("screen-ocr") !== -1) return "Screen OCR (Text Capture)";
        if (s.indexOf("screen-qr") !== -1) return "Screen QR Scanner";
        if (s.indexOf("wpctl set-volume") !== -1 && s.indexOf("+") !== -1) return "Volume Up";
        if (s.indexOf("wpctl set-volume") !== -1 && s.indexOf("-") !== -1) return "Volume Down";
        if (s.indexOf("wpctl set-mute") !== -1) return "Toggle Audio Mute";
        if (s.indexOf("playerctl play-pause") !== -1) return "Play / Pause Media";
        if (s.indexOf("playerctl next") !== -1) return "Next Track";
        if (s.indexOf("playerctl previous") !== -1) return "Previous Track";
        if (s.indexOf("brightnessctl") !== -1 && s.indexOf("+") !== -1) return "Brightness Up";
        if (s.indexOf("brightnessctl") !== -1 && s.indexOf("-") !== -1) return "Brightness Down";
        if (s.indexOf("hl.dsp.exec_cmd") !== -1) {
            const m = s.match(/hl\.dsp\.exec_cmd\(["']([^"']+)["']\)/);
            if (m) {
                const cmd = m[1];
                if (cmd === "kitty") return "Open Kitty Terminal";
                if (cmd === "nautilus") return "Open File Manager (Nautilus)";
                if (cmd.indexOf("google-chrome") !== -1) return "Open Web Browser";
                if (cmd === "btop") return "Process Monitor (btop)";
                if (cmd === "hyprlock") return "Lock Screen (Hyprlock)";
                return cmd;
            }
        }
        if (s.indexOf("window.close") !== -1) return "Close Active Window";
        if (s.indexOf("hl.dsp.exit") !== -1) return "Exit Hyprland Session";
        if (s.indexOf("fullscreen") !== -1) return "Toggle Fullscreen";
        if (s.indexOf("float") !== -1) return "Toggle Floating";
        if (s.indexOf("pseudo") !== -1) return "Toggle Pseudo Tile";
        if (s.indexOf("togglesplit") !== -1) return "Toggle Split Direction";
        if (s.indexOf("move +col") !== -1) return "Scroll Column Right";
        if (s.indexOf("move -col") !== -1) return "Scroll Column Left";
        if (s.indexOf("swapcol r") !== -1) return "Swap Column Right";
        if (s.indexOf("swapcol l") !== -1) return "Swap Column Left";
        if (s.indexOf("colresize +conf") !== -1) return "Widen Column";
        if (s.indexOf("colresize -conf") !== -1) return "Narrow Column";
        if (s.indexOf("promote") !== -1) return "Promote Window in Ribbon";
        if (s.indexOf("focus") !== -1) {
            const d = s.match(/direction\s*=\s*"(\w+)"/);
            if (d) return `Focus ${d[1]}`;
        }
        if (s.indexOf("window.drag") !== -1) return "Drag Move Window";
        if (s.indexOf("window.resize") !== -1) return "Drag Resize Window";
        return s;
    }

    function prettifyKey(rawKey) {
        return rawKey
            .replace(/mainMod\s*\.\.\s*["']\s*\+\s*/g, "SUPER + ")
            .replace(/["']/g, "")
            .replace(/\bSUPER_L\b/g, "SUPER")
            .replace(/\bslash\b/g, "/")
            .replace(/\bSHIFT \+ \//g, "?")
            .replace(/\bbracketright\b/g, "]")
            .replace(/\bbracketleft\b/g, "[")
            .replace(/\bequal\b/g, "=")
            .replace(/\bminus\b/g, "-")
            .replace(/\bgrave\b/g, "`")
            .replace(/\bPeriod\b/g, ".")
            .replace(/\bmouse:272\b/g, "LMB")
            .replace(/\bmouse:273\b/g, "RMB")
            .replace(/\s+/g, " ")
            .trim();
    }

    function parseHyprlandLua(content) {
        if (!content) return;
        const lines = content.split("\n");
        const cats = {};
        const catOrder = [];
        let currentCat = "General";
        const usedLetters = {};

        for (let i = 0; i < lines.length; i++) {
            const line = lines[i].trim();
            if (line.indexOf("-- ") === 0 && line.indexOf("====") === -1 && line.indexOf("----") === -1) {
                const header = line.substring(3).trim();
                if (header.length > 0 && header.length < 48 && header.indexOf("Prevent ") !== 0 && header.indexOf("Left ") !== 0 && header.indexOf("Right ") !== 0 && header.indexOf("Fallback ") !== 0) {
                    currentCat = header.replace(/\s*\([^)]*\)\s*$/, "");
                }
                continue;
            }
            if (line.indexOf("hl.bind(") === 0) {
                const m = line.match(/^hl\.bind\((.+?),\s*(.+?)(?:,\s*\{.*\})?\)$/);
                if (!m) continue;
                const keyStr = prettifyKey(m[1]);
                const desc = prettifyAction(m[2]);

                // Track used single-letter SUPER+<X>
                const singleMatch = keyStr.match(/^SUPER \+ ([A-Z])$/);
                if (singleMatch) {
                    usedLetters[singleMatch[1]] = true;
                }

                if (!cats[currentCat]) {
                    cats[currentCat] = [];
                    catOrder.push(currentCat);
                }
                cats[currentCat].push({ keys: keyStr, desc: desc });
            }
        }

        // Add workspace 1-9 summary if present
        if (content.indexOf("for i = 1, 9 do") !== -1) {
            const wsCat = "Workspaces";
            cats[wsCat] = [
                { keys: "SUPER + 1..9", desc: "Switch to Workspace 1–9" },
                { keys: "SUPER + SHIFT + 1..9", desc: "Move Window to Workspace 1–9" }
            ];
            catOrder.push(wsCat);
        }

        const out = [];
        for (let i = 0; i < catOrder.length; i++) {
            const title = catOrder[i];
            if (cats[title] && cats[title].length > 0) {
                out.push({ title: title, items: cats[title] });
            }
        }
        liveCategories = out;

        const alphabet = "ABCDEFGHIJKLMNOPQRSTUVWXYZ";
        const free = [];
        for (let i = 0; i < alphabet.length; i++) {
            const ch = alphabet[i];
            if (!usedLetters[ch]) free.push(ch);
        }
        freeKeysText = free.length > 0 ? free.join(", ") : "None";
    }

    onVisibleChanged: {
        if (visible) {
            searchQuery = "";
            hyprLuaView.reload();
            searchInput.forceActiveFocus();
        }
    }

    function matchesFilter(item) {
        const q = searchQuery.trim().toLowerCase();
        if (!q) return true;
        return item.keys.toLowerCase().indexOf(q) !== -1 || item.desc.toLowerCase().indexOf(q) !== -1;
    }

    function filteredItems(items) {
        return items.filter(matchesFilter);
    }

    // Backdrop click
    MouseArea {
        anchors.fill: parent
        onClicked: ShellState.shortcutsOpen = false
        Rectangle {
            anchors.fill: parent
            color: "#000000"
            opacity: 0.62
        }
    }

    Rectangle {
        id: card
        width: 940
        height: 660
        anchors.centerIn: parent
        radius: Theme.cardRadius
        color: ShellState.glassEnabled ? Qt.rgba(Theme.bgBase.r, Theme.bgBase.g, Theme.bgBase.b, 0.58) : Theme.bgModal
        border.color: ShellState.glassEnabled ? Qt.rgba(1, 1, 1, 0.14) : Theme.borderGlow
        border.width: 1
        clip: true

        LiquidGlassSurface {
            radius: Theme.cardRadius
            visible: ShellState.glassEnabled
            accentColor: Theme.accentSky
            showShadow: true
        }

        Keys.onEscapePressed: {
            if (root.searchQuery !== "") root.searchQuery = "";
            else ShellState.shortcutsOpen = false;
        }

        ColumnLayout {
            anchors.fill: parent
            anchors.margins: 22
            spacing: 14

            // Header + Search
            RowLayout {
                Layout.fillWidth: true
                spacing: 12

                Rectangle {
                    width: 38
                    height: 38
                    radius: 11
                    color: Qt.rgba(Theme.accentSky.r, Theme.accentSky.g, Theme.accentSky.b, 0.16)
                    border.color: Qt.rgba(Theme.accentSky.r, Theme.accentSky.g, Theme.accentSky.b, 0.35)
                    border.width: 1
                    Text {
                        anchors.centerIn: parent
                        text: "󰌌"
                        font.family: Theme.fontMono
                        font.pixelSize: 18
                        color: Theme.accentSky
                    }
                }

                ColumnLayout {
                    spacing: 1
                    Text {
                        text: "Keyboard Shortcuts Cheat Sheet"
                        font.family: Theme.fontFamily
                        font.pixelSize: 18
                        font.bold: true
                        color: Theme.textPrimary
                    }
                    Text {
                        text: "Live-synced from ~/.config/hypr/hyprland.lua • Press SUPER + ? anytime"
                        font.family: Theme.fontFamily
                        font.pixelSize: 11
                        color: Theme.textSecondary
                    }
                }

                Item { Layout.fillWidth: true }

                // Search bar
                Rectangle {
                    width: 260
                    height: 34
                    radius: 17
                    color: Qt.rgba(0, 0, 0, 0.35)
                    border.color: searchInput.activeFocus ? Theme.accentSky : Theme.borderDim
                    border.width: 1

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 12
                        anchors.rightMargin: 12
                        spacing: 8
                        Text { text: "󰍉"; font.family: Theme.fontMono; font.pixelSize: 13; color: Theme.textMuted }
                        TextInput {
                            id: searchInput
                            Layout.fillWidth: true
                            color: Theme.textPrimary
                            font.family: Theme.fontFamily
                            font.pixelSize: 12
                            clip: true
                            text: root.searchQuery
                            onTextChanged: root.searchQuery = text
                            Text {
                                anchors.fill: parent
                                text: "Filter shortcuts..."
                                color: Theme.textMuted
                                font: parent.font
                                visible: parent.text === ""
                            }
                        }
                    }
                }

                // Close button
                Rectangle {
                    width: 32
                    height: 32
                    radius: 16
                    color: closeHover.containsMouse ? Qt.rgba(1, 0.35, 0.35, 0.25) : Qt.rgba(255, 255, 255, 0.07)
                    border.color: Theme.borderDim
                    border.width: 1
                    Text {
                        anchors.centerIn: parent
                        text: "✕"
                        font.pixelSize: 13
                        color: Theme.textPrimary
                    }
                    MouseArea {
                        id: closeHover
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: ShellState.shortcutsOpen = false
                    }
                }
            }

            // 2-Column Scrollable Grid of Live Categories
            Flickable {
                Layout.fillWidth: true
                Layout.fillHeight: true
                contentHeight: gridCol.implicitHeight
                clip: true

                GridLayout {
                    id: gridCol
                    width: parent.width
                    columns: 2
                    columnSpacing: 14
                    rowSpacing: 14

                    Repeater {
                        model: root.liveCategories
                        delegate: Rectangle {
                            required property var modelData
                            readonly property var visibleItems: root.filteredItems(modelData.items)
                            visible: visibleItems.length > 0
                            Layout.fillWidth: true
                            Layout.alignment: Qt.AlignTop
                            implicitHeight: catCol.implicitHeight + 24
                            radius: 14
                            color: Qt.rgba(255, 255, 255, 0.05)
                            border.color: Theme.borderDim
                            border.width: 1

                            ColumnLayout {
                                id: catCol
                                anchors {
                                    top: parent.top
                                    left: parent.left
                                    right: parent.right
                                    margins: 12
                                }
                                spacing: 7

                                Text {
                                    text: modelData.title.toUpperCase()
                                    font.family: Theme.fontMono
                                    font.pixelSize: 10
                                    font.bold: true
                                    color: Theme.accentSky
                                    Layout.bottomMargin: 2
                                }

                                Repeater {
                                    model: visibleItems
                                    delegate: RowLayout {
                                        required property var modelData
                                        Layout.fillWidth: true
                                        spacing: 8

                                        Text {
                                            Layout.fillWidth: true
                                            text: modelData.desc
                                            font.family: Theme.fontFamily
                                            font.pixelSize: 12
                                            color: Theme.textPrimary
                                            elide: Text.ElideRight
                                        }

                                        Rectangle {
                                            height: 22
                                            radius: 6
                                            implicitWidth: keyTxt.implicitWidth + 12
                                            color: Qt.rgba(0, 0, 0, 0.42)
                                            border.color: Qt.rgba(255, 255, 255, 0.14)
                                            border.width: 1

                                            Text {
                                                id: keyTxt
                                                anchors.centerIn: parent
                                                text: modelData.keys
                                                font.family: Theme.fontMono
                                                font.pixelSize: 10
                                                font.bold: true
                                                color: Theme.textSecondary
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }

            // Footer
            RowLayout {
                Layout.fillWidth: true
                Text {
                    text: `Free single-letter SUPER keys: ${root.freeKeysText}`
                    font.family: Theme.fontMono
                    font.pixelSize: 10
                    color: Theme.textMuted
                }
                Item { Layout.fillWidth: true }
                Text {
                    text: "Esc to close"
                    font.family: Theme.fontMono
                    font.pixelSize: 10
                    color: Theme.textMuted
                }
            }
        }
    }
}
