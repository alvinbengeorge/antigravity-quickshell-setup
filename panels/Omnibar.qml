import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland
import "../theme"
import "../services"
import "../components"
import "../services/SpotlightEngine.js" as Spotlight

PanelWindow {
    id: omnibarWindow

    visible: ShellState.omnibarOpen
    color: "transparent"

    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }

    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.namespace: "quickshell:omnibar"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: ShellState.omnibarOpen ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

    property var parsedPlan: null
    property var spotlightResult: null
    property var matchedApps: []
    property var matchedFiles: []
    property int fileSearchLatency: 0
    property var matchedTimes: []
    property var matchedProcs: []
    property int activeIndex: 0
    property bool isExecuting: false
    property var commandHistory: []

    readonly property bool isFileSearchMode: {
        const t = omniInput.text.trim().toLowerCase();
        return t === "@file" || t.startsWith("@file ") || t.startsWith("@file:") || t.startsWith("file:");
    }
    readonly property bool isTimeMode: {
        const t = omniInput.text.trim().toLowerCase();
        return t === "@time" || t.startsWith("@time ") || t.startsWith("@time:");
    }
    readonly property bool isKillMode: {
        const t = omniInput.text.trim().toLowerCase();
        return t === "@kill" || t.startsWith("@kill ") || t.startsWith("@kill:");
    }

    readonly property var autofillTriggers: [
        { label: "@file",   fill: "@file ",     icon: "folder", accent: Theme.accentAmber },
        { label: "@time",   fill: "@time ",     icon: "clock",  accent: Theme.accentViolet },
        { label: "@timer",  fill: "@timer 25m", icon: "clock",  accent: Theme.accentCyan },
        { label: "@kill",   fill: "@kill ",     icon: "zap",    accent: Theme.accentRose },
        { label: "@uptime", fill: "@uptime",    icon: "clock",  accent: Theme.accentEmerald },
        { label: "@gh",     fill: "@gh ",       icon: "globe",  accent: Theme.accentSky },
        { label: "@jira",   fill: "@jira ",     icon: "check",  accent: Theme.accentSky }
    ]

    readonly property var recommendedActions: [
        { kind: "quick", title: "Search Files & Folders",  sub: "Instant Rust engine (@file)",   cmd: "@file ",     icon: "folder", accent: Theme.accentAmber,   badge: "@file" },
        { kind: "quick", title: "World Clock (50 Cities)", sub: "Accurate UTC/DST (@time)",      cmd: "@time ",     icon: "clock",  accent: Theme.accentViolet,  badge: "@time" },
        { kind: "quick", title: "Start 25m Focus Timer",   sub: "TopBar countdown (@timer 25m)", cmd: "@timer 25m", icon: "clock",  accent: Theme.accentCyan,    badge: "@timer" },
        { kind: "quick", title: "Kill Running Process",    sub: "SIGTERM / SIGKILL (@kill)",     cmd: "@kill ",     icon: "zap",    accent: Theme.accentRose,    badge: "@kill" },
        { kind: "quick", title: "System Uptime",           sub: "Boot time & uptime (@uptime)",  cmd: "@uptime",    icon: "clock",  accent: Theme.accentEmerald, badge: "@uptime" },
        { kind: "quick", title: "GitHub Jump",             sub: "Search PRs & repos (@gh)",      cmd: "@gh ",       icon: "globe",  accent: Theme.accentSky,     badge: "@gh" },
        { kind: "quick", title: "Jira Jump",               sub: "Open or search Jira (@jira)",   cmd: "@jira ",     icon: "check",  accent: Theme.accentSky,     badge: "@jira" }
    ]

    readonly property string activeModeTag: {
        if (isKillMode) return "KILL";
        if (isTimeMode) return "TIME";
        if (isFileSearchMode) return "FILE";
        if (spotlightResult) return (spotlightResult.mode || "CALC").toUpperCase();
        if (matchedApps.length > 0) return matchedApps.length === 1 ? "APP" : `${matchedApps.length} APPS`;
        if (parsedPlan && parsedPlan.actions && parsedPlan.actions.length > 0) return "AI";
        return "OMNIBAR";
    }

    readonly property color activeAccent: {
        if (isExecuting) return Theme.accentEmerald;
        if (isKillMode) return Theme.accentRose;
        if (isTimeMode) return Theme.accentViolet;
        if (isFileSearchMode || spotlightResult) return Theme.accentAmber;
        return Theme.accentCyan;
    }

    readonly property var arcItems: {
        if (isKillMode) return matchedProcs.map(p => ({ kind: "proc", data: p, title: p.comm, sub: `PID ${p.pid} • CPU ${p.cpu}%`, badge: "Kill", accent: Theme.accentRose }));
        if (isTimeMode) return matchedTimes.map(t => ({ kind: "time", data: t, title: t.name, sub: `${t.timeStr} • ${t.offsetLabel}`, badge: t.isRecent ? "RECENT" : t.flag, accent: Theme.accentViolet }));
        if (isFileSearchMode) return matchedFiles.map(f => ({ kind: "file", data: f, title: f.name, sub: f.parent || f.path, badge: f.size_str || (f.is_dir ? "DIR" : "FILE"), accent: Theme.accentAmber }));
        if (spotlightResult) return [{ kind: "spotlight", data: spotlightResult, title: spotlightResult.title || "RESULT", sub: String(spotlightResult.result || ""), badge: (spotlightResult.mode || "CALC").toUpperCase(), accent: Theme.accentAmber }];
        if (matchedApps.length > 0) {
            return matchedApps.map(a => {
                const rw = AppService.findRunningWindow(a);
                return {
                    kind: "app",
                    data: a,
                    runningWin: rw,
                    title: a.name,
                    sub: rw ? `Open on WS ${rw.workspace_id}` : (a.comment || a.genericName || a.execString || ""),
                    badge: rw ? `WS ${rw.workspace_id}` : "Launch",
                    accent: rw ? Theme.accentEmerald : Theme.accentCyan
                };
            });
        }
        if (parsedPlan && parsedPlan.actions && parsedPlan.actions.length > 0) {
            return parsedPlan.actions.map(act => ({ kind: "plan", data: act, title: act.description || act.tag || "Action", sub: act.command || "", badge: act.tag || "CMD", accent: Theme.accentViolet }));
        }
        if (omniInput.text.trim().length === 0) {
            const items = recommendedActions.slice();
            const hist = commandHistory || [];
            for (let i = 0; i < Math.min(4, hist.length); i++) {
                const h = hist[i];
                if (h && h.prompt) {
                    items.push({ kind: "history", title: h.prompt, sub: "Recent command", cmd: h.prompt, icon: "terminal", badge: "History", accent: Theme.textSecondary });
                }
            }
            return items;
        }
        return [{ kind: "fallback", data: omniInput.text.trim(), title: `Run "${omniInput.text.trim()}"`, sub: "Execute via Laya AI Engine", badge: "RUN", accent: Theme.accentViolet }];
    }

    readonly property var selectedArcItem: {
        if (arcItems.length > 0 && activeIndex >= 0 && activeIndex < arcItems.length) {
            return arcItems[activeIndex];
        }
        return null;
    }

    function findWaylandToplevel(address) {
        if (!address) return null;
        const cleanAddr = String(address).toLowerCase().replace(/^0x/, "");
        const list = Hyprland.toplevels.values || [];
        for (let i = 0; i < list.length; i++) {
            const tl = list[i];
            if (!tl) continue;
            const tlAddr = String(tl.address || "").toLowerCase().replace(/^0x/, "");
            if (tlAddr === cleanAddr) return tl.wayland || null;
        }
        return null;
    }

    function autofillTrigger(str) {
        omniInput.text = str;
        omniInput.forceActiveFocus();
        omniInput.cursorPosition = omniInput.text.length;
    }

    function refreshKillList() {
        const sub = omniInput.text.trim().replace(/^@kill[:\s]*/i, "").trim().toLowerCase();
        if (killListProc.running) killListProc.running = false;
        killListProc.filterSub = sub;
        killListProc.running = true;
    }

    function refreshTimeList() {
        const sub = omniInput.text.trim().replace(/^@time[:\s]*/i, "").trim();
        matchedTimes = Spotlight.listWorldClocks(sub, ShellState.recentTimeCities);
        activeIndex = 0;
    }

    // Smooth non-wrapping clamp (zero teleporting!)
    function moveSelection(delta) {
        const len = arcItems.length;
        if (len <= 0) return;
        activeIndex = Math.max(0, Math.min(len - 1, activeIndex + delta));
    }

    onVisibleChanged: {
        if (visible) {
            const initQuery = ShellState.omnibarInitialQuery || "";
            ShellState.omnibarInitialQuery = "";
            omniInput.text = initQuery;
            parsedPlan = null;
            spotlightResult = initQuery ? Spotlight.inspect(initQuery, { jiraService: JiraService, githubService: GithubService, systemStats: SystemStats }) : null;
            matchedApps = (!spotlightResult && initQuery) ? AppService.search(initQuery) : [];
            matchedFiles = [];
            matchedTimes = [];
            matchedProcs = [];
            activeIndex = 0;
            isExecuting = false;
            loadHistoryProc.running = true;
            WindowService.refresh();
            Hyprland.refreshToplevels();
            if (isFileSearchMode) fileSearchDebounceTimer.restart();
            else if (isTimeMode) refreshTimeList();
            else if (isKillMode) refreshKillList();
            Qt.callLater(() => {
                omniInput.forceActiveFocus();
                if (initQuery) omniInput.selectAll();
            });
        }
    }

    Connections {
        target: ShellState
        function onOmnibarInitialQueryChanged() {
            if (ShellState.omnibarOpen && ShellState.omnibarInitialQuery) {
                omniInput.text = ShellState.omnibarInitialQuery;
                ShellState.omnibarInitialQuery = "";
                omniInput.forceActiveFocus();
                omniInput.selectAll();
            }
        }
    }

    Connections {
        target: JiraService
        function onIssueFetched() {
            if (omnibarWindow.visible && omniInput.text.trim().length > 0) {
                omnibarWindow.spotlightResult = Spotlight.inspect(omniInput.text, { jiraService: JiraService, githubService: GithubService, systemStats: SystemStats });
            }
        }
    }

    Connections {
        target: GithubService
        function onPrFetched() {
            if (omnibarWindow.visible && omniInput.text.trim().length > 0) {
                omnibarWindow.spotlightResult = Spotlight.inspect(omniInput.text, { jiraService: JiraService, githubService: GithubService, systemStats: SystemStats });
            }
        }
    }

    Timer {
        id: dismissTimer
        interval: 120
        repeat: false
        onTriggered: ShellState.omnibarOpen = false
    }

    Process {
        id: loadHistoryProc
        command: ["laya-cmd", "--history"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const data = JSON.parse(text.trim());
                    if (Array.isArray(data)) omnibarWindow.commandHistory = data;
                } catch (e) {}
            }
        }
    }

    Timer {
        id: fileSearchDebounceTimer
        interval: 35
        repeat: false
        onTriggered: {
            if (!omnibarWindow.isFileSearchMode) {
                omnibarWindow.matchedFiles = [];
                return;
            }
            if (fileSearchProc.running) fileSearchProc.running = false;
            fileSearchProc.command = [
                Quickshell.env("HOME") + "/Desktop/personal/custom_quickshell/bin/file_search",
                "--limit", "30",
                omniInput.text.trim()
            ];
            fileSearchProc.running = true;
        }
    }

    Process {
        id: fileSearchProc
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const data = JSON.parse(text.trim());
                    if (data && Array.isArray(data.results)) {
                        omnibarWindow.matchedFiles = data.results;
                        omnibarWindow.fileSearchLatency = data.latency_ms || 1;
                        omnibarWindow.activeIndex = 0;
                    }
                } catch (e) {}
            }
        }
    }

    Process {
        id: killListProc
        running: false
        property string filterSub: ""
        command: ["sh", "-c", "ps -u $(id -u) -o pid=,pcpu=,pmem=,comm= --sort=-pcpu | head -n 40"]
        stdout: StdioCollector {
            onStreamFinished: {
                const lines = text.trim().split("\n");
                const sub = killListProc.filterSub;
                const out = [];
                for (let i = 0; i < lines.length; i++) {
                    const m = lines[i].trim().match(/^(\d+)\s+([\d.]+)\s+([\d.]+)\s+(.+)$/);
                    if (!m) continue;
                    const comm = m[4].trim();
                    if (comm === "ps" || comm === "sh") continue;
                    if (sub && comm.toLowerCase().indexOf(sub) === -1 && m[1].indexOf(sub) === -1) continue;
                    out.push({ pid: m[1], cpu: m[2], mem: m[3], comm: comm });
                }
                omnibarWindow.matchedProcs = out;
                omnibarWindow.activeIndex = 0;
            }
        }
    }

    Timer {
        id: parseDebounceTimer
        interval: 35
        repeat: false
        onTriggered: {
            const q = omniInput.text.trim();
            if (omnibarWindow.isKillMode || omnibarWindow.isTimeMode || omnibarWindow.isFileSearchMode || q.length === 0 || omnibarWindow.spotlightResult !== null || omnibarWindow.matchedApps.length > 0) {
                omnibarWindow.parsedPlan = null;
                return;
            }
            if (parsePlanProc.running) parsePlanProc.running = false;
            parsePlanProc.command = ["laya-cmd", "--json", q];
            parsePlanProc.running = true;
        }
    }

    Process {
        id: parsePlanProc
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const plan = JSON.parse(text.trim());
                    if (plan && plan.actions) omnibarWindow.parsedPlan = plan;
                } catch (e) {}
            }
        }
    }

    function executeSelected(forceSemantic, forceNewWindow) {
        const item = selectedArcItem;
        const query = omniInput.text.trim();

        if (!item) {
            if (query) {
                isExecuting = true;
                Quickshell.execDetached(["laya-cmd", query]);
                dismissTimer.restart();
            }
            return;
        }

        if (item.kind === "quick" || item.kind === "history") {
            autofillTrigger(item.cmd);
            return;
        }
        if (item.kind === "proc") {
            isExecuting = true;
            Quickshell.execDetached(["kill", forceSemantic ? "-9" : "-15", item.data.pid]);
            Quickshell.execDetached(["notify-send", "-a", "Antigravity", "Process Terminated", `${item.data.comm} (PID ${item.data.pid})`]);
            dismissTimer.restart();
            return;
        }
        if (item.kind === "time") {
            isExecuting = true;
            ShellState.recordRecentTimeCity(item.data.key);
            Quickshell.execDetached(["wl-copy", item.data.copyValue]);
            Quickshell.execDetached(["notify-send", "-a", "Antigravity", "World Clock Copied", item.data.copyValue]);
            dismissTimer.restart();
            return;
        }
        if (item.kind === "file") {
            isExecuting = true;
            if (forceSemantic) {
                const parentDir = item.data.path.substring(0, item.data.path.lastIndexOf("/"));
                Quickshell.execDetached(["xdg-open", parentDir || item.data.path]);
            } else {
                Quickshell.execDetached(["xdg-open", item.data.path]);
            }
            dismissTimer.restart();
            return;
        }
        if (item.kind === "spotlight") {
            const sr = item.data;
            isExecuting = true;
            if (sr.mode === "timer") {
                if (sr.timerAction === "stop") ShellState.stopFocusTimer();
                else ShellState.startFocusTimer(sr.timerSeconds, sr.timerLabel);
            } else if (sr.command) {
                ShellState.omnibarOpen = false;
                Quickshell.execDetached(["sh", "-c", "sleep 0.15 && " + sr.command]);
            } else if (sr.url) {
                Quickshell.execDetached(["xdg-open", sr.url]);
            } else if (sr.copyValue) {
                Quickshell.execDetached(["wl-copy", sr.copyValue]);
                Quickshell.execDetached(["notify-send", "-a", "Antigravity", "Copied to Clipboard", sr.copyValue]);
            }
            dismissTimer.restart();
            return;
        }
        if (item.kind === "app") {
            isExecuting = true;
            if (forceNewWindow) item.data.execute();
            else AppService.launchOrFocus(item.data);
            dismissTimer.restart();
            return;
        }

        isExecuting = true;
        Quickshell.execDetached(["laya-cmd", query]);
        dismissTimer.restart();
    }

    // Backdrop dimmer
    MouseArea {
        anchors.fill: parent
        onClicked: ShellState.omnibarOpen = false
        Rectangle {
            anchors.fill: parent
            color: "#000000"
            opacity: omnibarWindow.visible ? 0.62 : 0.0
            Behavior on opacity { NumberAnimation { duration: 150 } }
        }
    }

    // ── Centered Curved-Arc Stage ───────────────────────────────────────────
    Item {
        id: stageRoot
        anchors.fill: parent

        // 1. Top Floating Search Pill + Autofill Trigger Chips
        Rectangle {
            id: topPillContainer
            anchors.horizontalCenter: parent.horizontalCenter
            y: parent.height * 0.09
            width: Math.min(parent.width - 80, 740)
            height: 92
            radius: 22
            color: ShellState.glassEnabled ? Qt.rgba(Theme.bgBase.r, Theme.bgBase.g, Theme.bgBase.b, 0.78) : Theme.bgModal
            border.color: Qt.rgba(omnibarWindow.activeAccent.r, omnibarWindow.activeAccent.g, omnibarWindow.activeAccent.b, 0.55)
            border.width: 1.2

            LiquidGlassSurface {
                radius: 22
                visible: ShellState.glassEnabled
                accentColor: omnibarWindow.activeAccent
                showShadow: true
            }

            ColumnLayout {
                anchors.fill: parent
                anchors.leftMargin: 16
                anchors.rightMargin: 16
                anchors.topMargin: 10
                anchors.bottomMargin: 10
                spacing: 8

                // Search input row
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 10

                    Icon {
                        name: omnibarWindow.isExecuting ? "check" : (omnibarWindow.isFileSearchMode ? "folder" : (omnibarWindow.isTimeMode ? "clock" : "search"))
                        size: 16
                        color: omnibarWindow.activeAccent
                    }

                    TextInput {
                        id: omniInput
                        Layout.fillWidth: true
                        font.family: Theme.fontFamily
                        font.pixelSize: 15
                        color: Theme.textPrimary
                        selectionColor: Theme.accentCyan
                        selectedTextColor: Theme.textOnAccent
                        clip: true

                        Text {
                            text: "Apps, @file, @time, @timer 25m, @kill, math, currency, hex..."
                            font: parent.font
                            color: Theme.textMuted
                            visible: !parent.text && !parent.activeFocus
                            elide: Text.ElideRight
                        }

                        onTextChanged: {
                            omnibarWindow.activeIndex = 0;
                            if (omnibarWindow.isKillMode) {
                                omnibarWindow.spotlightResult = null;
                                omnibarWindow.matchedApps = [];
                                omnibarWindow.matchedFiles = [];
                                omnibarWindow.matchedTimes = [];
                                omnibarWindow.parsedPlan = null;
                                omnibarWindow.refreshKillList();
                                return;
                            }
                            omnibarWindow.matchedProcs = [];
                            if (omnibarWindow.isTimeMode) {
                                omnibarWindow.spotlightResult = null;
                                omnibarWindow.matchedApps = [];
                                omnibarWindow.matchedFiles = [];
                                omnibarWindow.parsedPlan = null;
                                omnibarWindow.refreshTimeList();
                                return;
                            }
                            omnibarWindow.matchedTimes = [];
                            if (omnibarWindow.isFileSearchMode) {
                                omnibarWindow.spotlightResult = null;
                                omnibarWindow.matchedApps = [];
                                omnibarWindow.parsedPlan = null;
                                fileSearchDebounceTimer.restart();
                                return;
                            }
                            omnibarWindow.matchedFiles = [];

                            const q = text.trim();
                            omnibarWindow.spotlightResult = q ? Spotlight.inspect(q, { jiraService: JiraService, githubService: GithubService, systemStats: SystemStats }) : null;
                            if (omnibarWindow.spotlightResult) {
                                omnibarWindow.matchedApps = [];
                                omnibarWindow.parsedPlan = null;
                                return;
                            }
                            omnibarWindow.matchedApps = q ? AppService.search(q) : [];
                            parseDebounceTimer.restart();
                        }

                        Keys.onPressed: event => {
                            if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
                                const forceSem = (event.modifiers & Qt.ControlModifier) !== 0;
                                const forceNew = (event.modifiers & Qt.ShiftModifier) !== 0;
                                omnibarWindow.executeSelected(forceSem, forceNew);
                                event.accepted = true;
                            } else if (event.key === Qt.Key_Down || event.key === Qt.Key_Tab) {
                                omnibarWindow.moveSelection(1);
                                event.accepted = true;
                            } else if (event.key === Qt.Key_Up || event.key === Qt.Key_Backtab) {
                                omnibarWindow.moveSelection(-1);
                                event.accepted = true;
                            } else if (event.key === Qt.Key_PageDown) {
                                omnibarWindow.moveSelection(4);
                                event.accepted = true;
                            } else if (event.key === Qt.Key_PageUp) {
                                omnibarWindow.moveSelection(-4);
                                event.accepted = true;
                            } else if (event.key === Qt.Key_Escape) {
                                if (omniInput.text !== "") omniInput.text = "";
                                else ShellState.omnibarOpen = false;
                                event.accepted = true;
                            } else if ((event.modifiers & Qt.ControlModifier) && event.key === Qt.Key_C && omniInput.selectedText.length === 0) {
                                const it = omnibarWindow.selectedArcItem;
                                if (it && it.kind === "file") {
                                    Quickshell.execDetached(["wl-copy", it.data.path]);
                                    Quickshell.execDetached(["notify-send", "-a", "Antigravity", "Path Copied", it.data.path]);
                                    event.accepted = true;
                                }
                            }
                        }
                    }

                    Rectangle {
                        height: 22
                        radius: 11
                        implicitWidth: modeTxt.implicitWidth + 14
                        color: Qt.rgba(omnibarWindow.activeAccent.r, omnibarWindow.activeAccent.g, omnibarWindow.activeAccent.b, 0.20)
                        border.color: omnibarWindow.activeAccent
                        border.width: 1
                        Text {
                            id: modeTxt
                            anchors.centerIn: parent
                            text: omnibarWindow.activeModeTag
                            font.family: Theme.fontMono
                            font.pixelSize: 10
                            font.bold: true
                            color: omnibarWindow.activeAccent
                        }
                    }

                    Rectangle {
                        width: 24
                        height: 24
                        radius: 12
                        color: clearHover.containsMouse ? Qt.rgba(1, 0.35, 0.35, 0.28) : "transparent"
                        Text { anchors.centerIn: parent; text: "✕"; font.pixelSize: 11; color: Theme.textSecondary }
                        MouseArea {
                            id: clearHover
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                if (omniInput.text !== "") omniInput.text = "";
                                else ShellState.omnibarOpen = false;
                            }
                        }
                    }
                }

                // Autofill trigger chips row
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 6

                    Repeater {
                        model: omnibarWindow.autofillTriggers
                        delegate: Rectangle {
                            required property var modelData
                            readonly property bool isCurrentTrigger: omniInput.text.trim().toLowerCase().indexOf(modelData.label) === 0
                            height: 26
                            radius: 13
                            implicitWidth: chipRow.implicitWidth + 16
                            color: isCurrentTrigger
                                ? Qt.rgba(modelData.accent.r, modelData.accent.g, modelData.accent.b, 0.25)
                                : (chipHover.containsMouse ? Qt.rgba(255, 255, 255, 0.12) : Qt.rgba(255, 255, 255, 0.05))
                            border.color: isCurrentTrigger ? modelData.accent : (chipHover.containsMouse ? Qt.rgba(1, 1, 1, 0.25) : Theme.borderDim)
                            border.width: 1

                            RowLayout {
                                id: chipRow
                                anchors.centerIn: parent
                                spacing: 5
                                Icon { name: modelData.icon; size: 11; color: modelData.accent }
                                Text {
                                    text: modelData.label
                                    font.family: Theme.fontMono
                                    font.pixelSize: 10
                                    font.bold: true
                                    color: isCurrentTrigger ? "#ffffff" : Theme.textSecondary
                                }
                            }

                            MouseArea {
                                id: chipHover
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: omnibarWindow.autofillTrigger(modelData.fill)
                            }
                        }
                    }

                    Item { Layout.fillWidth: true }
                }
            }
        }

        // 2. Main Split: Smooth Non-Wrapping Vertical Curved-Arc + Right Live Preview
        RowLayout {
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.top: topPillContainer.bottom
            anchors.topMargin: 20
            width: Math.min(parent.width - 80, 1040)
            height: 500
            spacing: 24

            // LEFT: Vertical Curved-Arc Carousel
            Item {
                id: arcViewport
                Layout.preferredWidth: 430
                Layout.fillHeight: true
                clip: true

                MouseArea {
                    anchors.fill: parent
                    acceptedButtons: Qt.NoButton
                    onWheel: wheel => {
                        if (wheel.angleDelta.y < 0) omnibarWindow.moveSelection(1);
                        else if (wheel.angleDelta.y > 0) omnibarWindow.moveSelection(-1);
                    }
                }

                Repeater {
                    model: omnibarWindow.arcItems
                    delegate: Item {
                        id: arcItem
                        required property var modelData
                        required property int index

                        readonly property int diff: index - omnibarWindow.activeIndex
                        readonly property int absDiff: Math.abs(diff)
                        readonly property bool isSelected: diff === 0
                        readonly property color itemAccent: modelData.accent || Theme.accentCyan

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
                            visible: isSelected
                            color: arcItem.itemAccent
                            opacity: 0.16
                        }

                        Rectangle {
                            anchors.fill: parent
                            radius: isSelected ? 18 : 14
                            color: isSelected
                                ? Qt.rgba(Theme.bgBase.r, Theme.bgBase.g, Theme.bgBase.b, 0.86)
                                : Qt.rgba(Theme.bgBase.r, Theme.bgBase.g, Theme.bgBase.b, 0.62)
                            border.color: isSelected
                                ? "#ffffff"
                                : (itemHover.containsMouse ? Qt.rgba(1, 1, 1, 0.36) : Qt.rgba(1, 1, 1, 0.14))
                            border.width: isSelected ? 1.8 : 1
                            clip: true

                            RowLayout {
                                anchors.fill: parent
                                anchors.leftMargin: 12
                                anchors.rightMargin: 12
                                spacing: 10

                                Rectangle {
                                    width: isSelected ? 40 : 34
                                    height: isSelected ? 40 : 34
                                    radius: 10
                                    color: Qt.rgba(arcItem.itemAccent.r, arcItem.itemAccent.g, arcItem.itemAccent.b, 0.18)
                                    border.color: Qt.rgba(arcItem.itemAccent.r, arcItem.itemAccent.g, arcItem.itemAccent.b, 0.45)
                                    border.width: 1
                                    clip: true

                                    Image {
                                        anchors.centerIn: parent
                                        width: isSelected ? 24 : 20
                                        height: isSelected ? 24 : 20
                                        fillMode: Image.PreserveAspectFit
                                        asynchronous: false
                                        sourceSize.width: 48
                                        sourceSize.height: 48
                                        visible: modelData.kind === "app" && Boolean(modelData.data && modelData.data.icon)
                                        source: (modelData.kind === "app" && modelData.data && modelData.data.icon) ? Quickshell.iconPath(modelData.data.icon, true) : ""
                                    }

                                    Text {
                                        anchors.centerIn: parent
                                        visible: modelData.kind === "time"
                                        text: (modelData.data && modelData.data.flag) ? modelData.data.flag : "⏰"
                                        font.pixelSize: isSelected ? 18 : 15
                                    }

                                    Icon {
                                        anchors.centerIn: parent
                                        visible: modelData.kind !== "app" && modelData.kind !== "time"
                                        name: modelData.icon || (modelData.kind === "file" ? "file-text" : (modelData.kind === "proc" ? "zap" : "terminal"))
                                        size: isSelected ? 16 : 14
                                        color: arcItem.itemAccent
                                    }
                                }

                                ColumnLayout {
                                    Layout.fillWidth: true
                                    spacing: 2
                                    Text {
                                        Layout.fillWidth: true
                                        text: modelData.title || ""
                                        font.family: Theme.fontFamily
                                        font.pixelSize: isSelected ? 13 : 12
                                        font.bold: isSelected
                                        color: isSelected ? "#ffffff" : Theme.textPrimary
                                        elide: Text.ElideRight
                                    }
                                    Text {
                                        Layout.fillWidth: true
                                        text: modelData.sub || ""
                                        font.family: Theme.fontMono
                                        font.pixelSize: 10
                                        color: isSelected ? arcItem.itemAccent : Theme.textMuted
                                        elide: Text.ElideRight
                                    }
                                }

                                Rectangle {
                                    visible: Boolean(modelData.badge)
                                    height: 22
                                    radius: 11
                                    implicitWidth: bTxt.implicitWidth + 12
                                    color: isSelected
                                        ? Qt.rgba(arcItem.itemAccent.r, arcItem.itemAccent.g, arcItem.itemAccent.b, 0.25)
                                        : Qt.rgba(255, 255, 255, 0.06)
                                    border.color: isSelected ? arcItem.itemAccent : "transparent"
                                    border.width: 1
                                    Text {
                                        id: bTxt
                                        anchors.centerIn: parent
                                        text: modelData.badge || ""
                                        font.family: Theme.fontMono
                                        font.pixelSize: 9
                                        font.bold: true
                                        color: isSelected ? "#ffffff" : Theme.textMuted
                                    }
                                }
                            }

                            MouseArea {
                                id: itemHover
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    if (isSelected) omnibarWindow.executeSelected(false, false);
                                    else omnibarWindow.activeIndex = index;
                                }
                            }
                        }
                    }
                }
            }

            // RIGHT: Liquid Glass Live Preview / Inspector Pane
            Rectangle {
                Layout.fillWidth: true
                Layout.fillHeight: true
                radius: 22
                color: ShellState.glassEnabled ? Qt.rgba(Theme.bgBase.r, Theme.bgBase.g, Theme.bgBase.b, 0.66) : Theme.bgModal
                border.color: Qt.rgba(1, 1, 1, 0.16)
                border.width: 1
                clip: true

                LiquidGlassSurface {
                    radius: 22
                    visible: ShellState.glassEnabled
                    accentColor: omnibarWindow.activeAccent
                    showShadow: true
                }

                ColumnLayout {
                    anchors.fill: parent
                    anchors.margins: 22
                    spacing: 14
                    visible: omnibarWindow.selectedArcItem !== null

                    readonly property var sel: omnibarWindow.selectedArcItem

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 12

                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 2
                            Text {
                                Layout.fillWidth: true
                                text: parent.parent.parent.sel ? parent.parent.parent.sel.title : ""
                                font.family: Theme.fontFamily
                                font.pixelSize: 18
                                font.bold: true
                                color: Theme.textPrimary
                                elide: Text.ElideRight
                            }
                            Text {
                                Layout.fillWidth: true
                                text: parent.parent.parent.sel ? (parent.parent.parent.sel.sub || "") : ""
                                font.family: Theme.fontMono
                                font.pixelSize: 11
                                color: omnibarWindow.activeAccent
                                elide: Text.ElideRight
                            }
                        }

                        Rectangle {
                            visible: Boolean(parent.parent.sel && parent.parent.sel.kind === "app" && parent.parent.sel.runningWin)
                            height: 30
                            radius: 15
                            implicitWidth: newWinTxt.implicitWidth + 18
                            color: Qt.rgba(255, 255, 255, 0.08)
                            border.color: Theme.borderDim
                            border.width: 1
                            Text { id: newWinTxt; anchors.centerIn: parent; text: "⇧↵ New"; font.family: Theme.fontMono; font.pixelSize: 10; font.bold: true; color: Theme.textPrimary }
                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: omnibarWindow.executeSelected(false, true)
                            }
                        }

                        Rectangle {
                            height: 30
                            radius: 15
                            implicitWidth: actBtnTxt.implicitWidth + 22
                            color: omnibarWindow.activeAccent
                            Text {
                                id: actBtnTxt
                                anchors.centerIn: parent
                                text: {
                                    const s = parent.parent.parent.sel;
                                    if (!s) return "↵ Run";
                                    if (s.kind === "app") return s.runningWin ? `↵ WS ${s.runningWin.workspace_id}` : "↵ Launch";
                                    if (s.kind === "time") return "↵ Copy Time";
                                    if (s.kind === "file") return "↵ Open";
                                    if (s.kind === "proc") return "↵ Kill";
                                    if (s.kind === "quick" || s.kind === "history") return "↵ Autofill";
                                    if (s.kind === "spotlight" && s.data.mode === "timer") return s.data.timerAction === "stop" ? "↵ Stop" : "↵ Start";
                                    if (s.kind === "spotlight" && s.data.url) return "↵ Open URL";
                                    if (s.kind === "spotlight" && s.data.copyValue) return "↵ Copy";
                                    return "↵ Run";
                                }
                                font.family: Theme.fontFamily
                                font.pixelSize: 11
                                font.bold: true
                                color: "#071018"
                            }
                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: omnibarWindow.executeSelected(false, false)
                            }
                        }
                    }

                    Rectangle { Layout.fillWidth: true; height: 1; color: Qt.rgba(1, 1, 1, 0.10) }

                    Item {
                        Layout.fillWidth: true
                        Layout.fillHeight: true

                        readonly property var sel: parent.sel

                        // 1. APP PREVIEW (with Live ScreencopyView if running)
                        ColumnLayout {
                            anchors.fill: parent
                            visible: parent.sel && parent.sel.kind === "app"
                            spacing: 12

                            readonly property var rw: (parent.sel && parent.sel.runningWin) ? parent.sel.runningWin : null
                            readonly property var tl: rw ? omnibarWindow.findWaylandToplevel(rw.address) : null

                            Rectangle {
                                Layout.fillWidth: true
                                Layout.fillHeight: true
                                visible: parent.rw !== null
                                radius: 14
                                color: Qt.rgba(0, 0, 0, 0.40)
                                border.color: Theme.accentEmerald
                                border.width: 1
                                clip: true

                                ScreencopyView {
                                    anchors.fill: parent
                                    captureSource: parent.parent.tl
                                    live: omnibarWindow.visible && parent.visible
                                    paintCursor: false
                                    visible: captureSource !== null
                                }

                                Rectangle {
                                    anchors.bottom: parent.bottom
                                    anchors.left: parent.left
                                    anchors.right: parent.right
                                    height: 36
                                    color: Qt.rgba(0, 0, 0, 0.72)
                                    Text {
                                        anchors.centerIn: parent
                                        width: parent.width - 20
                                        text: parent.parent.parent.rw ? `LIVE ON WS ${parent.parent.parent.rw.workspace_id} — ${parent.parent.parent.rw.title}` : ""
                                        font.family: Theme.fontMono
                                        font.pixelSize: 10
                                        color: Theme.accentEmerald
                                        elide: Text.ElideRight
                                        horizontalAlignment: Text.AlignHCenter
                                    }
                                }
                            }

                            ColumnLayout {
                                Layout.alignment: Qt.AlignCenter
                                Layout.fillWidth: true
                                Layout.fillHeight: true
                                visible: parent.rw === null
                                spacing: 12
                                Image {
                                    Layout.alignment: Qt.AlignHCenter
                                    width: 72
                                    height: 72
                                    fillMode: Image.PreserveAspectFit
                                    asynchronous: false
                                    sourceSize.width: 144
                                    sourceSize.height: 144
                                    source: (parent.parent.parent.sel && parent.parent.parent.sel.data && parent.parent.parent.sel.data.icon) ? Quickshell.iconPath(parent.parent.parent.sel.data.icon, true) : ""
                                }
                                Text {
                                    Layout.alignment: Qt.AlignHCenter
                                    text: (parent.parent.parent.sel && parent.parent.parent.sel.data) ? (parent.parent.parent.sel.data.comment || parent.parent.parent.sel.data.execString || "Ready to launch") : ""
                                    font.family: Theme.fontFamily
                                    font.pixelSize: 13
                                    color: Theme.textSecondary
                                    wrapMode: Text.Wrap
                                    horizontalAlignment: Text.AlignHCenter
                                    Layout.maximumWidth: 420
                                }
                            }
                        }

                        // 2. WORLD CLOCK PREVIEW
                        ColumnLayout {
                            anchors.centerIn: parent
                            visible: parent.sel && parent.sel.kind === "time"
                            spacing: 10
                            Text {
                                Layout.alignment: Qt.AlignHCenter
                                text: (parent.parent.sel && parent.parent.sel.data && parent.parent.sel.data.flag) ? parent.parent.sel.data.flag : "⏰"
                                font.pixelSize: 44
                            }
                            Text {
                                Layout.alignment: Qt.AlignHCenter
                                text: (parent.parent.sel && parent.parent.sel.data && parent.parent.sel.data.timeStr) ? parent.parent.sel.data.timeStr : ""
                                font.family: Theme.fontMono
                                font.pixelSize: 38
                                font.bold: true
                                color: Theme.textPrimary
                            }
                            Text {
                                Layout.alignment: Qt.AlignHCenter
                                text: (parent.parent.sel && parent.parent.sel.data) ? `${parent.parent.sel.data.name} • ${parent.parent.sel.data.expression}` : ""
                                font.family: Theme.fontFamily
                                font.pixelSize: 13
                                color: Theme.accentViolet
                            }
                        }

                        // 3. FILE PREVIEW
                        ColumnLayout {
                            anchors.fill: parent
                            visible: parent.sel && parent.sel.kind === "file"
                            spacing: 10
                            readonly property string fPath: (parent.sel && parent.sel.data && parent.sel.data.path) ? parent.sel.data.path : ""
                            readonly property bool isImgFile: /\.(png|jpe?g|webp|gif|svg)$/i.test(fPath)

                            Image {
                                Layout.fillWidth: true
                                Layout.fillHeight: true
                                visible: parent.isImgFile
                                source: parent.isImgFile ? ("file://" + parent.fPath) : ""
                                fillMode: Image.PreserveAspectFit
                                asynchronous: true
                            }

                            ColumnLayout {
                                Layout.alignment: Qt.AlignCenter
                                Layout.fillWidth: true
                                Layout.fillHeight: true
                                visible: !parent.isImgFile
                                spacing: 8
                                Icon { Layout.alignment: Qt.AlignHCenter; name: "folder"; size: 42; color: Theme.accentAmber }
                                Text {
                                    Layout.alignment: Qt.AlignHCenter
                                    text: parent.parent.fPath
                                    font.family: Theme.fontMono
                                    font.pixelSize: 11
                                    color: Theme.textSecondary
                                    wrapMode: Text.WrapAnywhere
                                    Layout.maximumWidth: 440
                                    horizontalAlignment: Text.AlignHCenter
                                }
                                Text {
                                    Layout.alignment: Qt.AlignHCenter
                                    text: (parent.parent.parent.sel && parent.parent.parent.sel.data) ? `${parent.parent.parent.sel.data.size_str || ""} • ${parent.parent.parent.sel.data.mtime_str || ""}` : ""
                                    font.family: Theme.fontMono
                                    font.pixelSize: 10
                                    color: Theme.textMuted
                                }
                            }
                        }

                        // 4. PROCESS PREVIEW
                        ColumnLayout {
                            anchors.centerIn: parent
                            visible: parent.sel && parent.sel.kind === "proc"
                            spacing: 10
                            Text {
                                Layout.alignment: Qt.AlignHCenter
                                text: (parent.parent.sel && parent.parent.sel.data) ? `PID ${parent.parent.sel.data.pid}` : ""
                                font.family: Theme.fontMono
                                font.pixelSize: 32
                                font.bold: true
                                color: Theme.accentRose
                            }
                            Text {
                                Layout.alignment: Qt.AlignHCenter
                                text: (parent.parent.sel && parent.parent.sel.data) ? `CPU ${parent.parent.sel.data.cpu}%  •  MEM ${parent.parent.sel.data.mem}%` : ""
                                font.family: Theme.fontMono
                                font.pixelSize: 13
                                color: Theme.textSecondary
                            }
                            Text {
                                Layout.alignment: Qt.AlignHCenter
                                text: "↵ SIGTERM (Graceful)  •  Ctrl+↵ SIGKILL (Force)"
                                font.family: Theme.fontMono
                                font.pixelSize: 10
                                color: Theme.textMuted
                            }
                        }

                        // 5. RECOMMENDED / SPOTLIGHT / HISTORY PREVIEW
                        ColumnLayout {
                            anchors.centerIn: parent
                            visible: parent.sel && parent.sel.kind !== "app" && parent.sel.kind !== "time" && parent.sel.kind !== "file" && parent.sel.kind !== "proc"
                            spacing: 12

                            Rectangle {
                                Layout.alignment: Qt.AlignHCenter
                                visible: Boolean(parent.parent.sel && parent.parent.sel.kind === "spotlight" && parent.parent.sel.data.mode === "color")
                                width: 120
                                height: 120
                                radius: 24
                                color: (parent.parent.sel && parent.parent.sel.data && parent.parent.sel.data.hex) ? parent.parent.sel.data.hex : "#38BDF8"
                                border.color: Qt.rgba(1, 1, 1, 0.35)
                                border.width: 2
                            }

                            Text {
                                Layout.alignment: Qt.AlignHCenter
                                text: {
                                    const s = parent.parent.sel;
                                    if (!s) return "";
                                    if (s.kind === "spotlight") return String(s.data.result || "");
                                    return s.cmd || s.sub || s.title;
                                }
                                font.family: Theme.fontMono
                                font.pixelSize: 28
                                font.bold: true
                                color: Theme.textPrimary
                                wrapMode: Text.Wrap
                                horizontalAlignment: Text.AlignHCenter
                                Layout.maximumWidth: 460
                            }

                            Text {
                                Layout.alignment: Qt.AlignHCenter
                                text: {
                                    const s = parent.parent.sel;
                                    if (!s) return "";
                                    if (s.kind === "spotlight") return s.data.expression || "";
                                    return s.sub || "";
                                }
                                font.family: Theme.fontFamily
                                font.pixelSize: 13
                                color: Theme.textSecondary
                                wrapMode: Text.Wrap
                                horizontalAlignment: Text.AlignHCenter
                                Layout.maximumWidth: 440
                            }
                        }
                    }

                    Text {
                        Layout.alignment: Qt.AlignRight
                        text: "↑↓ / Wheel Scroll Arc  •  ↵ Run / Jump  •  ⇧↵ New Window  •  Esc Close"
                        font.family: Theme.fontMono
                        font.pixelSize: 10
                        color: Theme.textMuted
                    }
                }
            }
        }
    }
}
