pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import "../theme"

Singleton {
    id: root

    readonly property string statePath: Quickshell.env("HOME") + "/.local/state/quickshell/user/antigravity-workflows.json"

    property var workflows: []
    property bool running: false
    property int runningWorkflowIndex: -1
    property int runningStepIndex: -1
    property var stepStatuses: ({})   // stepIdx -> "pending" | "running" | "done" | "error" | "skipped"
    property string lastOutput: ""
    property string lastError: ""

    property int _activeWfIdx: -1
    property int _activeStepIdx: -1

    readonly property var togglePresets: [
        { key: "liteMode:on",     label: "Lite Mode: ON" },
        { key: "liteMode:off",    label: "Lite Mode: OFF" },
        { key: "liteMode:toggle", label: "Lite Mode: Toggle" },
        { key: "dnd:on",          label: "DND: ON (30m)" },
        { key: "dnd:off",         label: "DND: OFF" },
        { key: "dnd:toggle",      label: "DND: Toggle" },
        { key: "timer:25m",       label: "Focus Timer: 25m" },
        { key: "timer:15m",       label: "Focus Timer: 15m" },
        { key: "timer:stop",      label: "Focus Timer: Stop" },
        { key: "mic:mute",        label: "Mic: Mute" },
        { key: "mic:unmute",      label: "Mic: Unmute" },
        { key: "mic:toggle",      label: "Mic: Toggle" },
        { key: "workspace:1",     label: "Workspace 1" },
        { key: "workspace:2",     label: "Workspace 2" },
        { key: "workspace:3",     label: "Workspace 3" },
        { key: "workspace:4",     label: "Workspace 4" },
        { key: "workspace:5",     label: "Workspace 5" },
        { key: "workspace:6",     label: "Workspace 6" },
        { key: "workspace:7",     label: "Workspace 7" },
        { key: "workspace:8",     label: "Workspace 8" },
        { key: "workspace:9",     label: "Workspace 9" }
    ]

    readonly property var ipcPresets: [
        { cmd: "wallpaper next",            desc: "Next wallpaper" },
        { cmd: "wallpaper prev",            desc: "Previous wallpaper" },
        { cmd: "wallpaper themeMode",       desc: "Wallpaper: Theme palette mode" },
        { cmd: "wallpaper gradientMode",    desc: "Wallpaper: Gradient mode" },
        { cmd: "wallpaper toggleGradient",  desc: "Toggle wallpaper gradient" },
        { cmd: "font next",                 desc: "Cycle font preset" },
        { cmd: "font cupertino",            desc: "Font: Cupertino" },
        { cmd: "font nordic",               desc: "Font: Nordic" },
        { cmd: "font google",               desc: "Font: Google" },
        { cmd: "skybox toggle",             desc: "Toggle 3D Skybox" },
        { cmd: "plastic toggle",            desc: "Toggle Liquid Glass" },
        { cmd: "liteMode toggle",           desc: "Toggle Lite Mode" },
        { cmd: "liteMode enable",           desc: "Enable Lite Mode" },
        { cmd: "liteMode disable",          desc: "Disable Lite Mode" },
        { cmd: "timer start 25",            desc: "Start 25m Focus Timer" },
        { cmd: "timer stop",                desc: "Stop Focus Timer" },
        { cmd: "media playPause",           desc: "Play / Pause media" },
        { cmd: "media next",                desc: "Next media track" },
        { cmd: "media previous",            desc: "Previous media track" },
        { cmd: "clock toggleFormat",        desc: "Toggle 12h / 24h clock" },
        { cmd: "clock toggle",              desc: "Toggle Desktop Clock" },
        { cmd: "brightness up",             desc: "Increase brightness" },
        { cmd: "brightness down",           desc: "Decrease brightness" },
        { cmd: "displaySettings toggle",    desc: "Open Display Studio" },
        { cmd: "displaySettings identify",  desc: "Identify monitors" },
        { cmd: "docker toggle",             desc: "Open Docker Manager" },
        { cmd: "systemMonitor cpu",         desc: "System Monitor (CPU)" },
        { cmd: "systemMonitor ram",         desc: "System Monitor (RAM)" },
        { cmd: "widgets reset",             desc: "Reset widget positions" }
    ]

    readonly property var appPresets: [
        { cmd: "kitty",                     desc: "Terminal (Kitty)" },
        { cmd: "google-chrome",             desc: "Google Chrome" },
        { cmd: "zeditor",                   desc: "Zed Editor" },
        { cmd: "nautilus",                  desc: "Files (Nautilus)" },
        { cmd: "teams-for-linux",           desc: "Microsoft Teams" },
        { cmd: "flatpak run com.rtosta.zapzap", desc: "ZapZap (WhatsApp)" },
        { cmd: "kitty -e btop",             desc: "btop System Monitor" }
    ]

    function defaultWorkflows() {
        return [
            {
                id: "work-mode",
                name: "Work Mode",
                subtitle: "Dev IDE, Browser & Full Effects",
                icon: "cpu",
                accent: "#38bdf8",
                steps: [
                    { id: "w1", type: "toggle", value: "liteMode:off", label: "Disable Lite Mode", enabled: true },
                    { id: "w2", type: "toggle", value: "dnd:off", label: "Turn Off DND", enabled: true },
                    { id: "w3", type: "app", value: "Google Chrome", workspace: 2, label: "Open Chrome (WS 2)", enabled: true },
                    { id: "w4", type: "bash", value: "docker ps --format '{{.Names}}' | head -n 5", label: "Check Docker Stacks", enabled: true },
                    { id: "w5", type: "osd", value: "Work Mode Ready", label: "Show Ready OSD", enabled: true }
                ]
            },
            {
                id: "meeting-ready",
                name: "Meeting Ready",
                subtitle: "DND + Lite Mode + Teams",
                icon: "headphones",
                accent: "#10b981",
                steps: [
                    { id: "m1", type: "toggle", value: "dnd:on", label: "Enable DND (30m)", enabled: true },
                    { id: "m2", type: "toggle", value: "liteMode:on", label: "Enable Lite Mode", enabled: true },
                    { id: "m3", type: "app", value: "Teams", workspace: 3, label: "Focus/Open Teams (WS 3)", enabled: true },
                    { id: "m4", type: "osd", value: "Meeting Ready", label: "Show Ready OSD", enabled: true }
                ]
            },
            {
                id: "deep-focus",
                name: "Deep Focus",
                subtitle: "25m Sprint + Silence Notifications",
                icon: "clock",
                accent: "#a855f7",
                steps: [
                    { id: "f1", type: "toggle", value: "dnd:on", label: "Enable DND (30m)", enabled: true },
                    { id: "f2", type: "toggle", value: "timer:25m", label: "Start 25m Focus Timer", enabled: true },
                    { id: "f3", type: "osd", value: "Deep Focus Started", label: "Show Focus OSD", enabled: true }
                ]
            },
            {
                id: "sys-cleanup",
                name: "System Boost",
                subtitle: "Drop Page Caches & Check RAM",
                icon: "zap",
                accent: "#f59e0b",
                steps: [
                    { id: "c1", type: "bash", value: "~/Desktop/personal/custom_quickshell/bin/system_monitor drop_caches", label: "Drop Page Caches", enabled: true },
                    { id: "c2", type: "wait", value: "1", label: "Wait 1s", enabled: true },
                    { id: "c3", type: "bash", value: "free -h | awk 'NR==2{print \"RAM Used: \" $3 \" / \" $2 \" (Avail: \" $7 \")\"}'", label: "Report Free RAM", enabled: true },
                    { id: "c4", type: "osd", value: "Memory Boosted", label: "Show Boost OSD", enabled: true }
                ]
            }
        ];
    }

    function accentColorFor(wf) {
        if (!wf || !wf.accent) return Theme.accentCyan;
        return wf.accent;
    }

    function toggleLabel(key) {
        for (let i = 0; i < togglePresets.length; i++) {
            if (togglePresets[i].key === key) return togglePresets[i].label;
        }
        return key || "Toggle";
    }

    function saveWorkflows() {
        const json = JSON.stringify({ workflows: root.workflows }, null, 2);
        const dir = Quickshell.env("HOME") + "/.local/state/quickshell/user";
        saveProc.running = false;
        saveProc.command = [
            "python3", "-c",
            "import os,sys; d=sys.argv[1]; p=sys.argv[2]; os.makedirs(d, exist_ok=True); open(p,'w').write(sys.argv[3])",
            dir, root.statePath, json
        ];
        saveProc.running = true;
    }

    Component.onCompleted: {
        TaskRunnerService.refresh();
    }

    Process {
        id: saveProc
        running: false
    }

    Process {
        id: loaderProc
        running: true
        command: ["cat", root.statePath]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const raw = text.trim();
                    if (raw.length > 0) {
                        const parsed = JSON.parse(raw);
                        if (parsed && Array.isArray(parsed.workflows) && parsed.workflows.length > 0) {
                            root.workflows = parsed.workflows;
                            return;
                        }
                    }
                } catch (e) {
                    console.log("[WorkflowService] Load fallback to defaults:", e);
                }
                root.workflows = root.defaultWorkflows();
                root.saveWorkflows();
            }
        }
        onExited: (code) => {
            if (code !== 0 && root.workflows.length === 0) {
                root.workflows = root.defaultWorkflows();
                root.saveWorkflows();
            }
        }
    }

    function _cloneWorkflows() {
        return JSON.parse(JSON.stringify(root.workflows));
    }

    function createWorkflow(name) {
        const list = _cloneWorkflows();
        const accents = ["#38bdf8", "#10b981", "#a855f7", "#f59e0b", "#f43f5e"];
        const idx = list.length;
        list.push({
            id: "wf-" + Date.now(),
            name: (name && name.trim()) ? name.trim() : `Workflow ${idx + 1}`,
            subtitle: "Custom automation pipeline",
            icon: "zap",
            accent: accents[idx % accents.length],
            steps: [
                { id: "s-" + Date.now(), type: "bash", value: "echo 'Hello from Workflow!'", label: "Run Shell Command", enabled: true }
            ]
        });
        root.workflows = list;
        root.saveWorkflows();
        return idx;
    }

    function duplicateWorkflow(idx) {
        if (idx < 0 || idx >= root.workflows.length) return idx;
        const list = _cloneWorkflows();
        const copy = JSON.parse(JSON.stringify(list[idx]));
        copy.id = "wf-" + Date.now();
        copy.name = copy.name + " (Copy)";
        list.splice(idx + 1, 0, copy);
        root.workflows = list;
        root.saveWorkflows();
        return idx + 1;
    }

    function deleteWorkflow(idx) {
        if (idx < 0 || idx >= root.workflows.length) return 0;
        const list = _cloneWorkflows();
        list.splice(idx, 1);
        if (list.length === 0) list.push(...defaultWorkflows());
        root.workflows = list;
        root.saveWorkflows();
        return Math.max(0, Math.min(idx, list.length - 1));
    }

    function renameWorkflow(idx, newName) {
        if (idx < 0 || idx >= root.workflows.length) return;
        const list = _cloneWorkflows();
        list[idx].name = newName;
        root.workflows = list;
        root.saveWorkflows();
    }

    function addStep(wfIdx, type) {
        if (wfIdx < 0 || wfIdx >= root.workflows.length) return;
        const list = _cloneWorkflows();
        const t = type || "bash";
        let step = { id: "s-" + Date.now(), type: t, enabled: true };
        if (t === "bash") {
            step.value = "echo 'Step executed'";
            step.label = "Bash Command";
        } else if (t === "app") {
            step.value = "kitty";
            step.workspace = 0;
            step.label = "Launch App";
        } else if (t === "toggle") {
            step.value = "liteMode:toggle";
            step.label = "Toggle Lite Mode";
        } else if (t === "wait") {
            step.value = "2";
            step.label = "Wait 2s";
        } else if (t === "ipc") {
            step.value = "wallpaper next";
            step.label = "Quickshell IPC";
        } else if (t === "task") {
            const tasks = TaskRunnerService.tasks || [];
            step.value = tasks.length > 0 ? tasks[0].name : "";
            step.taskId = tasks.length > 0 ? tasks[0].id : "";
            step.label = "Task Runner Task";
        } else {
            step.type = "osd";
            step.value = "Workflow Step Done";
            step.label = "Show OSD";
        }
        if (!Array.isArray(list[wfIdx].steps)) list[wfIdx].steps = [];
        list[wfIdx].steps.push(step);
        root.workflows = list;
        root.saveWorkflows();
    }

    function updateStep(wfIdx, stepIdx, patch) {
        if (wfIdx < 0 || wfIdx >= root.workflows.length) return;
        const list = _cloneWorkflows();
        const steps = list[wfIdx].steps || [];
        if (stepIdx < 0 || stepIdx >= steps.length) return;
        const cur = steps[stepIdx];
        for (const k in patch) cur[k] = patch[k];
        steps[stepIdx] = cur;
        list[wfIdx].steps = steps;
        root.workflows = list;
        root.saveWorkflows();
    }

    function toggleStep(wfIdx, stepIdx) {
        if (wfIdx < 0 || wfIdx >= root.workflows.length) return;
        const cur = root.workflows[wfIdx].steps[stepIdx];
        if (!cur) return;
        updateStep(wfIdx, stepIdx, { enabled: cur.enabled === false });
    }

    function moveStep(wfIdx, fromIdx, toIdx) {
        if (wfIdx < 0 || wfIdx >= root.workflows.length) return;
        const list = _cloneWorkflows();
        const steps = list[wfIdx].steps || [];
        if (fromIdx < 0 || fromIdx >= steps.length || toIdx < 0 || toIdx >= steps.length || fromIdx === toIdx) return;
        const moved = steps.splice(fromIdx, 1)[0];
        steps.splice(toIdx, 0, moved);
        list[wfIdx].steps = steps;
        root.workflows = list;
        root.saveWorkflows();
    }

    function deleteStep(wfIdx, stepIdx) {
        if (wfIdx < 0 || wfIdx >= root.workflows.length) return;
        const list = _cloneWorkflows();
        const steps = list[wfIdx].steps || [];
        if (stepIdx < 0 || stepIdx >= steps.length) return;
        steps.splice(stepIdx, 1);
        list[wfIdx].steps = steps;
        root.workflows = list;
        root.saveWorkflows();
    }

    // ── Sequential Runner ────────────────────────────────────────────────────
    function runWorkflowByName(name) {
        const q = (name || "").toLowerCase().trim();
        for (let i = 0; i < root.workflows.length; i++) {
            if ((root.workflows[i].name || "").toLowerCase() === q) {
                runWorkflow(i);
                return;
            }
        }
        OsdService.show("custom", "Not Found", 0, "zap", `Workflow "${name}"`, Theme.accentRose, false);
    }

    function runWorkflow(idx) {
        if (idx < 0 || idx >= root.workflows.length) return;
        stopWorkflow();
        const wf = root.workflows[idx];
        const steps = wf.steps || [];
        const initStatus = {};
        for (let i = 0; i < steps.length; i++) {
            initStatus[i] = steps[i].enabled === false ? "skipped" : "pending";
        }
        root.stepStatuses = initStatus;
        root.runningWorkflowIndex = idx;
        root.runningStepIndex = -1;
        root._activeWfIdx = idx;
        root._activeStepIdx = -1;
        root.lastOutput = "";
        root.lastError = "";
        root.running = true;
        _advanceStep();
    }

    function stopWorkflow() {
        root.running = false;
        waitTimer.stop();
        if (bashProc.running) bashProc.running = false;
        root.runningStepIndex = -1;
    }

    function _setStepStatus(stepIdx, status) {
        const next = Object.assign({}, root.stepStatuses);
        next[stepIdx] = status;
        root.stepStatuses = next;
    }

    function _advanceStep() {
        if (!root.running) return;
        const wf = root.workflows[root._activeWfIdx];
        if (!wf || !Array.isArray(wf.steps)) {
            root.running = false;
            root.runningStepIndex = -1;
            return;
        }

        let nextIdx = root._activeStepIdx + 1;
        while (nextIdx < wf.steps.length && wf.steps[nextIdx].enabled === false) {
            _setStepStatus(nextIdx, "skipped");
            nextIdx++;
        }

        if (nextIdx >= wf.steps.length) {
            root.running = false;
            root.runningStepIndex = -1;
            OsdService.show("custom", "Complete", 1.0, "zap", wf.name || "Workflow", Theme.accentEmerald, false);
            return;
        }

        root._activeStepIdx = nextIdx;
        root.runningStepIndex = nextIdx;
        _setStepStatus(nextIdx, "running");

        const step = wf.steps[nextIdx];
        const t = step.type || "bash";

        if (t === "bash") {
            bashProc.running = false;
            bashProc.command = ["sh", "-c", step.value || "true"];
            bashProc.running = true;
        } else if (t === "ipc") {
            const parts = (step.value || "").trim().split(/\s+/).filter(Boolean);
            if (parts.length >= 2) {
                bashProc.running = false;
                bashProc.command = ["qs", "-c", "antigravity", "ipc", "call"].concat(parts);
                bashProc.running = true;
            } else {
                _setStepStatus(nextIdx, "error");
                root.lastError = "IPC step needs at least: <target> <method>";
                Qt.callLater(_advanceStep);
            }
        } else if (t === "task") {
            const tasks = TaskRunnerService.tasks || [];
            const targetName = (step.value || "").trim().toLowerCase();
            let matched = null;
            for (let i = 0; i < tasks.length; i++) {
                if ((step.taskId && tasks[i].id === step.taskId) || (tasks[i].name || "").trim().toLowerCase() === targetName) {
                    matched = tasks[i];
                    break;
                }
            }
            if (matched && matched.id) {
                bashProc.running = false;
                bashProc.command = [TaskRunnerService.scriptPath, "run", String(matched.id)];
                bashProc.running = true;
            } else {
                _setStepStatus(nextIdx, "error");
                root.lastError = "Task not found in TaskRunner: " + (step.value || "(empty)");
                Qt.callLater(_advanceStep);
            }
        } else if (t === "wait") {
            const secs = Math.max(0.2, Math.min(300, Number(step.value || 1)));
            waitTimer.interval = Math.round(secs * 1000);
            waitTimer.start();
        } else if (t === "app") {
            const ws = Number(step.workspace || 0);
            if (ws > 0) {
                Quickshell.execDetached(["hyprctl", "dispatch", "workspace", String(ws)]);
            }
            const target = (step.value || "").trim();
            if (target.length > 0) {
                const apps = AppService.allApps || [];
                const lower = target.toLowerCase();
                let matchedApp = null;
                for (let i = 0; i < apps.length; i++) {
                    if ((apps[i].name || "").trim().toLowerCase() === lower) {
                        matchedApp = apps[i];
                        break;
                    }
                }
                if (!matchedApp) {
                    const hits = AppService.search(target) || [];
                    if (hits.length > 0) matchedApp = hits[0];
                }
                if (matchedApp && ws === 0) {
                    AppService.launchOrFocus(matchedApp);
                } else if (matchedApp) {
                    matchedApp.execute();
                } else {
                    Quickshell.execDetached(["sh", "-c", target]);
                }
            }
            _setStepStatus(nextIdx, "done");
            Qt.callLater(_advanceStep);
        } else if (t === "toggle") {
            _executeToggle(step.value || "");
            _setStepStatus(nextIdx, "done");
            Qt.callLater(_advanceStep);
        } else if (t === "osd") {
            OsdService.show("custom", "Workflow", 1.0, "zap", step.value || wf.name, Theme.accentCyan, false);
            _setStepStatus(nextIdx, "done");
            Qt.callLater(_advanceStep);
        } else {
            _setStepStatus(nextIdx, "done");
            Qt.callLater(_advanceStep);
        }
    }

    function _executeToggle(key) {
        if (key === "liteMode:on") { if (!ShellState.liteMode) ShellState.toggleLiteMode(); }
        else if (key === "liteMode:off") { if (ShellState.liteMode) ShellState.toggleLiteMode(); }
        else if (key === "liteMode:toggle") { ShellState.toggleLiteMode(); }
        else if (key === "dnd:on") { NotificationService.enableTimedDnd(30); }
        else if (key === "dnd:off") { if (NotificationService.dnd) NotificationService.toggleDnd(); }
        else if (key === "dnd:toggle") { NotificationService.toggleDnd(); }
        else if (key === "timer:25m") { ShellState.startFocusTimer(25 * 60, "Focus"); }
        else if (key === "timer:15m") { ShellState.startFocusTimer(15 * 60, "Focus"); }
        else if (key === "timer:stop") { ShellState.stopFocusTimer(); }
        else if (key === "mic:mute") { Quickshell.execDetached(["wpctl", "set-mute", "@DEFAULT_AUDIO_SOURCE@", "1"]); }
        else if (key === "mic:unmute") { Quickshell.execDetached(["wpctl", "set-mute", "@DEFAULT_AUDIO_SOURCE@", "0"]); }
        else if (key === "mic:toggle") { Quickshell.execDetached(["wpctl", "set-mute", "@DEFAULT_AUDIO_SOURCE@", "toggle"]); }
        else if (key.startsWith("workspace:")) {
            const ws = key.split(":")[1] || "1";
            Quickshell.execDetached(["hyprctl", "dispatch", "workspace", ws]);
        }
    }

    Timer {
        id: waitTimer
        repeat: false
        onTriggered: {
            if (!root.running) return;
            root._setStepStatus(root._activeStepIdx, "done");
            root._advanceStep();
        }
    }

    Process {
        id: bashProc
        running: false
        stdout: StdioCollector {
            onStreamFinished: {
                const out = text.trim();
                if (out.length > 0) root.lastOutput = out;
            }
        }
        stderr: StdioCollector {
            onStreamFinished: {
                const err = text.trim();
                if (err.length > 0) root.lastError = err;
            }
        }
        onExited: (code) => {
            if (!root.running) return;
            root._setStepStatus(root._activeStepIdx, code === 0 ? "done" : "error");
            root._advanceStep();
        }
    }
}
