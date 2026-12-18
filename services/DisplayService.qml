pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
    id: root

    property var monitors: []
    property bool loading: false
    property bool saving: false
    property bool identifyActive: false
    property string statusMessage: ""

    property bool autoHotplugProfile: true
    property string _lastScreenSig: ""
    property bool _initialScreensCaptured: false

    readonly property string saveScriptPath: Quickshell.env("HOME") + "/Desktop/personal/custom_quickshell/bin/save_display_layout"

    Timer {
        id: identifyTimer
        interval: 2600
        repeat: false
        onTriggered: root.identifyActive = false
    }

    Timer {
        id: statusClearTimer
        interval: 3200
        repeat: false
        onTriggered: root.statusMessage = ""
    }

    Process {
        id: queryProc
        running: false
        command: ["hyprctl", "monitors", "all", "-j"]
        stdout: StdioCollector {
            id: queryCollector
            onStreamFinished: {
                root.loading = false;
                try {
                    const raw = queryCollector.text.trim();
                    if (!raw) return;
                    const data = JSON.parse(raw);
                    if (!Array.isArray(data)) return;

                    const parsed = data.map(m => {
                        const hz = m.refreshRate ? Number(m.refreshRate).toFixed(2) : "60.00";
                        const curMode = (m.width && m.height) ? `${m.width}x${m.height}@${hz}` : "preferred";
                        const modes = Array.isArray(m.availableModes) ? m.availableModes : [];
                        const uniqueModes = [];
                        const seen = {};
                        for (let i = 0; i < modes.length; i++) {
                            const cleaned = String(modes[i]).replace(/Hz$/i, "");
                            if (!seen[cleaned]) {
                                seen[cleaned] = true;
                                uniqueModes.push(cleaned);
                            }
                        }
                        if (curMode !== "preferred" && !seen[curMode] && uniqueModes.length > 0) {
                            // keep current exact or closest
                        }
                        return {
                            id: m.id,
                            name: m.name || "",
                            description: m.description || m.model || m.name || "",
                            make: m.make || "",
                            model: m.model || "",
                            width: Number(m.width || 1920),
                            height: Number(m.height || 1080),
                            refreshRate: Number(m.refreshRate || 60),
                            mode: uniqueModes.length > 0 ? pickClosestMode(uniqueModes, m.width, m.height, m.refreshRate) : curMode,
                            x: Number(m.x || 0),
                            y: Number(m.y || 0),
                            scale: Number(m.scale || 1),
                            transform: Number(m.transform || 0),
                            disabled: Boolean(m.disabled),
                            focused: Boolean(m.focused),
                            mirrorOf: (m.mirrorOf && m.mirrorOf !== "none") ? m.mirrorOf : "none",
                            availableModes: uniqueModes,
                            activeWorkspace: m.activeWorkspace ? String(m.activeWorkspace.name || m.activeWorkspace.id || "") : ""
                        };
                    });
                    root.monitors = parsed;
                } catch (e) {
                    console.log("DisplayService parse error:", e);
                }
            }
        }
    }

    Process {
        id: saveProc
        running: false
        command: [root.saveScriptPath, "[]"]
        stdout: StdioCollector {
            id: saveOutCollector
            onStreamFinished: {
                root.saving = false;
                if (saveOutCollector.text.indexOf("Saved monitor layout") !== -1) {
                    root.setStatus("Saved permanently to Hyprland config");
                } else {
                    root.setStatus("Failed to save display layout");
                }
                Qt.callLater(root.refresh);
            }
        }
    }

    function pickClosestMode(modes, width, height, hz) {
        if (!modes || modes.length === 0) return "preferred";
        const prefix = `${width}x${height}@`;
        let best = modes[0];
        let bestDiff = 999999;
        for (let i = 0; i < modes.length; i++) {
            const mode = modes[i];
            if (mode.indexOf(prefix) === 0) {
                const mHz = parseFloat(mode.split("@")[1]) || 60;
                const diff = Math.abs(mHz - (hz || 60));
                if (diff < bestDiff) {
                    bestDiff = diff;
                    best = mode;
                }
            }
        }
        return best;
    }

    function setStatus(msg) {
        root.statusMessage = msg;
        statusClearTimer.restart();
    }

    function refresh() {
        if (!queryProc.running) {
            root.loading = true;
            queryProc.running = true;
        }
    }

    function identify() {
        root.identifyActive = true;
        identifyTimer.restart();
    }

    function buildHyprLuaCall(m) {
        if (m.disabled) {
            return `hl.monitor({ output = "${m.name}", disabled = true })`;
        }
        const mode = m.mode || "preferred";
        const pos = `${Math.round(m.x)}x${Math.round(m.y)}`;
        const scale = m.scale || 1;
        const fields = [
            `output = "${m.name}"`,
            `mode = "${mode}"`,
            `position = "${pos}"`,
            `scale = ${scale}`,
            `transform = ${Number(m.transform || 0)}`
        ];
        if (m.mirrorOf && m.mirrorOf !== "none" && m.mirrorOf !== m.name) {
            fields.push(`mirror = "${m.mirrorOf}"`);
        } else {
            fields.push(`mirror = ""`);
        }
        return `hl.monitor({ ${fields.join(", ")} })`;
    }

    Process {
        id: applyProc
        running: false
        command: ["hyprctl", "eval", ""]
        stdout: StdioCollector {
            id: applyCollector
            onStreamFinished: {
                const out = applyCollector.text.trim();
                if (out === "ok" || out === "") {
                    root.setStatus("Applied display layout live");
                } else {
                    root.setStatus("Hyprland: " + out);
                }
                refreshDelayTimer.restart();
            }
        }
    }

    function buildRehomeCalls(monitorsList) {
        const active = (monitorsList || []).filter(m => !m.disabled);
        if (active.length === 0) return [];
        const calls = [];
        if (active.length === 1) {
            const target = active[0].name;
            for (let ws = 1; ws <= 9; ws++) {
                calls.push(`hl.dispatch(hl.dsp.workspace.move({ workspace = "${ws}", monitor = "${target}" }))`);
            }
        } else {
            let ext = null;
            let internal = null;
            for (let i = 0; i < active.length; i++) {
                if (active[i].name.indexOf("eDP") === 0) internal = active[i].name;
                else if (!ext) ext = active[i].name;
            }
            if (!internal) internal = active[0].name;
            if (!ext) ext = active[1] ? active[1].name : internal;
            for (let ws = 1; ws <= 5; ws++) {
                calls.push(`hl.dispatch(hl.dsp.workspace.move({ workspace = "${ws}", monitor = "${ext}" }))`);
            }
            for (let ws = 6; ws <= 9; ws++) {
                calls.push(`hl.dispatch(hl.dsp.workspace.move({ workspace = "${ws}", monitor = "${internal}" }))`);
            }
        }
        return calls;
    }

    function applyLive(monitorsList) {
        if (!monitorsList || monitorsList.length === 0) return;
        const calls = [];
        for (let i = 0; i < monitorsList.length; i++) {
            calls.push(buildHyprLuaCall(monitorsList[i]));
        }
        const rehome = buildRehomeCalls(monitorsList);
        for (let i = 0; i < rehome.length; i++) {
            calls.push(rehome[i]);
        }
        applyProc.command = ["hyprctl", "eval", calls.join("; ")];
        applyProc.running = true;
    }

    function savePermanent(monitorsList) {
        if (!monitorsList || monitorsList.length === 0) return;
        applyLive(monitorsList);
        root.saving = true;
        saveProc.command = [root.saveScriptPath, JSON.stringify(monitorsList)];
        saveProc.running = true;
    }

    function currentScreenSignature() {
        const screens = Quickshell.screens || [];
        const names = [];
        for (let i = 0; i < screens.length; i++) {
            names.push(screens[i].name);
        }
        names.sort();
        return names.join(",");
    }

    Timer {
        id: hotplugTimer
        interval: 750
        repeat: false
        onTriggered: {
            const sig = root.currentScreenSignature();
            if (sig === root._lastScreenSig) return;
            const prev = root._lastScreenSig ? root._lastScreenSig.split(",") : [];
            const curr = sig ? sig.split(",") : [];
            root._lastScreenSig = sig;
            root.refresh();

            if (!root.autoHotplugProfile) return;
            // External monitor added
            if (curr.length > prev.length && curr.some(n => n.indexOf("eDP") !== 0)) {
                root.setStatus("External display detected — applying HDMI Left profile");
                const ext = curr.find(n => n.indexOf("eDP") !== 0);
                const internal = curr.find(n => n.indexOf("eDP") === 0);
                if (ext && internal) {
                    const calls = [
                        `hl.monitor({ output = "${ext}", mode = "1920x1080@60", position = "0x0", scale = 1, transform = 0, mirror = "" })`,
                        `hl.monitor({ output = "${internal}", mode = "1920x1080@60.06", position = "1920x0", scale = 1, transform = 0, mirror = "" })`
                    ];
                    for (let ws = 1; ws <= 5; ws++) calls.push(`hl.dispatch(hl.dsp.workspace.move({ workspace = "${ws}", monitor = "${ext}" }))`);
                    for (let ws = 6; ws <= 9; ws++) calls.push(`hl.dispatch(hl.dsp.workspace.move({ workspace = "${ws}", monitor = "${internal}" }))`);
                    applyProc.command = ["hyprctl", "eval", calls.join("; ")];
                    applyProc.running = true;
                }
            } else if (curr.length === 1 && prev.length > 1) {
                const only = curr[0];
                root.setStatus(`Display unplugged — re-homing workspaces to ${only}`);
                const calls = [`hl.monitor({ output = "${only}", mode = "preferred", position = "0x0", scale = 1, transform = 0, mirror = "" })`];
                for (let ws = 1; ws <= 9; ws++) calls.push(`hl.dispatch(hl.dsp.workspace.move({ workspace = "${ws}", monitor = "${only}" }))`);
                applyProc.command = ["hyprctl", "eval", calls.join("; ")];
                applyProc.running = true;
            }
        }
    }

    Connections {
        target: Quickshell
        function onScreensChanged() {
            if (!root._initialScreensCaptured) {
                root._lastScreenSig = root.currentScreenSignature();
                root._initialScreensCaptured = true;
                return;
            }
            hotplugTimer.restart();
        }
    }

    Timer {
        id: refreshDelayTimer
        interval: 350
        repeat: false
        onTriggered: root.refresh()
    }

    Component.onCompleted: {
        _lastScreenSig = currentScreenSignature();
        _initialScreensCaptured = true;
        refresh();
    }
}
