pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
    id: root

    // Current live compositor values
    property int gapsIn: 4
    property int gapsOut: 8
    property int borderSize: 2
    property int rounding: 10
    property real activeOpacity: 1.0
    property real inactiveOpacity: 0.92
    property bool blurEnabled: true
    property int blurSize: 6
    property int blurPasses: 2
    property bool shadowEnabled: true
    property int shadowRange: 28
    property bool animationsEnabled: true

    // Active preset label ("" when customized)
    property string activePreset: ""
    property bool dirty: false
    property bool savedFlash: false
    property var _snapshot: null

    readonly property string homeDir: Quickshell.env("HOME") || "/home/alvin"
    readonly property string statePath: homeDir + "/.local/state/quickshell/user/hyprland-tuner.json"
    readonly property string luaPath: homeDir + "/.config/hypr/antigravity-tuner.lua"

    readonly property var presets: [
        {
            id: "clean", name: "Clean", desc: "Balanced daily",
            gapsIn: 4, gapsOut: 8, borderSize: 2, rounding: 10,
            activeOpacity: 1.0, inactiveOpacity: 0.92,
            blurEnabled: true, blurSize: 6, blurPasses: 2,
            shadowEnabled: true, shadowRange: 28, animationsEnabled: true
        },
        {
            id: "bento", name: "Bento", desc: "Airy & rounded",
            gapsIn: 10, gapsOut: 18, borderSize: 2, rounding: 18,
            activeOpacity: 0.96, inactiveOpacity: 0.86,
            blurEnabled: true, blurSize: 10, blurPasses: 3,
            shadowEnabled: true, shadowRange: 36, animationsEnabled: true
        },
        {
            id: "sharp", name: "Sharp", desc: "Minimal focus",
            gapsIn: 2, gapsOut: 4, borderSize: 1, rounding: 0,
            activeOpacity: 1.0, inactiveOpacity: 0.96,
            blurEnabled: false, blurSize: 4, blurPasses: 1,
            shadowEnabled: false, shadowRange: 10, animationsEnabled: true
        },
        {
            id: "dreamy", name: "Dreamy", desc: "Heavy glass",
            gapsIn: 8, gapsOut: 14, borderSize: 2, rounding: 16,
            activeOpacity: 0.88, inactiveOpacity: 0.78,
            blurEnabled: true, blurSize: 12, blurPasses: 4,
            shadowEnabled: true, shadowRange: 44, animationsEnabled: true
        }
    ]

    function currentObj() {
        return {
            gapsIn: root.gapsIn,
            gapsOut: root.gapsOut,
            borderSize: root.borderSize,
            rounding: root.rounding,
            activeOpacity: Number(root.activeOpacity.toFixed(2)),
            inactiveOpacity: Number(root.inactiveOpacity.toFixed(2)),
            blurEnabled: root.blurEnabled,
            blurSize: root.blurSize,
            blurPasses: root.blurPasses,
            shadowEnabled: root.shadowEnabled,
            shadowRange: root.shadowRange,
            animationsEnabled: root.animationsEnabled
        };
    }

    function takeSnapshot() {
        root._snapshot = root.currentObj();
        root.dirty = false;
    }

    function applyObj(o, markDirty) {
        if (!o) return;
        if (o.gapsIn !== undefined) root.gapsIn = Math.max(0, Math.min(24, Math.round(o.gapsIn)));
        if (o.gapsOut !== undefined) root.gapsOut = Math.max(0, Math.min(40, Math.round(o.gapsOut)));
        if (o.borderSize !== undefined) root.borderSize = Math.max(0, Math.min(6, Math.round(o.borderSize)));
        if (o.rounding !== undefined) root.rounding = Math.max(0, Math.min(28, Math.round(o.rounding)));
        if (o.activeOpacity !== undefined) root.activeOpacity = Math.max(0.60, Math.min(1.0, Number(o.activeOpacity)));
        if (o.inactiveOpacity !== undefined) root.inactiveOpacity = Math.max(0.50, Math.min(1.0, Number(o.inactiveOpacity)));
        if (o.blurEnabled !== undefined) root.blurEnabled = Boolean(o.blurEnabled);
        if (o.blurSize !== undefined) root.blurSize = Math.max(1, Math.min(16, Math.round(o.blurSize)));
        if (o.blurPasses !== undefined) root.blurPasses = Math.max(1, Math.min(4, Math.round(o.blurPasses)));
        if (o.shadowEnabled !== undefined) root.shadowEnabled = Boolean(o.shadowEnabled);
        if (o.shadowRange !== undefined) root.shadowRange = Math.max(0, Math.min(60, Math.round(o.shadowRange)));
        if (o.animationsEnabled !== undefined) root.animationsEnabled = Boolean(o.animationsEnabled);
        if (markDirty) root.dirty = true;
        root.syncPresetBadge();
        liveApplyTimer.restart();
    }

    function syncPresetBadge() {
        for (let i = 0; i < root.presets.length; i++) {
            const p = root.presets[i];
            if (p.gapsIn === root.gapsIn
                && p.gapsOut === root.gapsOut
                && p.borderSize === root.borderSize
                && p.rounding === root.rounding
                && Math.abs(p.activeOpacity - root.activeOpacity) < 0.005
                && Math.abs(p.inactiveOpacity - root.inactiveOpacity) < 0.005
                && p.blurEnabled === root.blurEnabled
                && p.shadowEnabled === root.shadowEnabled
                && p.animationsEnabled === root.animationsEnabled) {
                root.activePreset = p.id;
                return;
            }
        }
        root.activePreset = "";
    }

    function setValue(key, val) {
        if (root[key] === val) return;
        root[key] = val;
        root.dirty = true;
        root.syncPresetBadge();
        liveApplyTimer.restart();
    }

    function applyPreset(presetId) {
        const key = String(presetId || "").toLowerCase();
        for (let i = 0; i < root.presets.length; i++) {
            if (root.presets[i].id === key) {
                root.applyObj(root.presets[i], true);
                return;
            }
        }
    }

    function revert() {
        if (root._snapshot) {
            root.applyObj(root._snapshot, false);
            root.dirty = false;
        }
    }

    function pushLive() {
        const cmds = [
            `hyprctl --batch "` +
            `keyword general:gaps_in ${root.gapsIn}; ` +
            `keyword general:gaps_out ${root.gapsOut}; ` +
            `keyword general:border_size ${root.borderSize}; ` +
            `keyword decoration:rounding ${root.rounding}; ` +
            `keyword decoration:active_opacity ${root.activeOpacity.toFixed(2)}; ` +
            `keyword decoration:inactive_opacity ${root.inactiveOpacity.toFixed(2)}; ` +
            `keyword decoration:blur:enabled ${root.blurEnabled ? 1 : 0}; ` +
            `keyword decoration:blur:size ${root.blurSize}; ` +
            `keyword decoration:blur:passes ${root.blurPasses}; ` +
            `keyword decoration:shadow:enabled ${root.shadowEnabled ? 1 : 0}; ` +
            `keyword decoration:shadow:range ${root.shadowRange}; ` +
            `keyword animations:enabled ${root.animationsEnabled ? 1 : 0}` +
            `"`
        ];
        Quickshell.execDetached(["sh", "-c", cmds[0]]);
    }

    function save() {
        const obj = root.currentObj();
        const jsonText = JSON.stringify(obj, null, 2);
        const luaText =
            "-- Auto-generated by Antigravity Hyprland Layout & Compositor Tuner\n" +
            "-- Loaded safely by hyprland.lua via pcall(dofile, ...)\n" +
            "if hl and hl.config then\n" +
            "    hl.config({\n" +
            "        general = {\n" +
            `            gaps_in = ${obj.gapsIn},\n` +
            `            gaps_out = ${obj.gapsOut},\n` +
            `            border_size = ${obj.borderSize},\n` +
            "        },\n" +
            "        decoration = {\n" +
            `            rounding = ${obj.rounding},\n` +
            `            active_opacity = ${obj.activeOpacity.toFixed(2)},\n` +
            `            inactive_opacity = ${obj.inactiveOpacity.toFixed(2)},\n` +
            "            blur = {\n" +
            `                enabled = ${obj.blurEnabled},\n` +
            `                size = ${obj.blurSize},\n` +
            `                passes = ${obj.blurPasses},\n` +
            "            },\n" +
            "            shadow = {\n" +
            `                enabled = ${obj.shadowEnabled},\n` +
            `                range = ${obj.shadowRange},\n` +
            "            },\n" +
            "        },\n" +
            "        animations = {\n" +
            `            enabled = ${obj.animationsEnabled},\n` +
            "        },\n" +
            "    })\n" +
            "end\n";

        Quickshell.execDetached([
            "sh", "-c",
            "mkdir -p \"$(dirname \"$1\")\" \"$(dirname \"$3\")\" && printf '%s' \"$2\" > \"$1\" && printf '%s' \"$4\" > \"$3\"",
            "_", root.statePath, jsonText, root.luaPath, luaText
        ]);

        root.pushLive();
        root._snapshot = obj;
        root.dirty = false;
        root.savedFlash = true;
        savedFlashTimer.restart();
        Quickshell.execDetached(["notify-send", "-a", "Antigravity Tuner", "Layout Saved", "Applied live & saved to antigravity-tuner.lua"]);
    }

    function readLiveFromHyprland() {
        if (probeProc.running) return;
        probeProc.running = true;
    }

    Timer {
        id: liveApplyTimer
        interval: 28
        repeat: false
        onTriggered: root.pushLive()
    }

    Timer {
        id: savedFlashTimer
        interval: 1800
        repeat: false
        onTriggered: root.savedFlash = false
    }

    Process {
        id: probeProc
        running: false
        command: [
            "python3", "-c",
            "import json, subprocess\n" +
            "def get(k):\n" +
            "    try:\n" +
            "        out = subprocess.check_output(['hyprctl', 'getoption', k, '-j'], text=True, timeout=2)\n" +
            "        return json.loads(out)\n" +
            "    except Exception: return {}\n" +
            "def css_int(k, d):\n" +
            "    v = get(k)\n" +
            "    if 'css' in v:\n" +
            "        try: return int(v['css'].split()[0])\n" +
            "        except Exception: pass\n" +
            "    return int(v.get('int', d))\n" +
            "res = {\n" +
            "    'gapsIn': css_int('general:gaps_in', 4),\n" +
            "    'gapsOut': css_int('general:gaps_out', 8),\n" +
            "    'borderSize': int(get('general:border_size').get('int', 2)),\n" +
            "    'rounding': int(get('decoration:rounding').get('int', 10)),\n" +
            "    'activeOpacity': round(float(get('decoration:active_opacity').get('float', 1.0)), 2),\n" +
            "    'inactiveOpacity': round(float(get('decoration:inactive_opacity').get('float', 0.92)), 2),\n" +
            "    'blurEnabled': bool(get('decoration:blur:enabled').get('bool', True)),\n" +
            "    'blurSize': int(get('decoration:blur:size').get('int', 6)),\n" +
            "    'blurPasses': int(get('decoration:blur:passes').get('int', 2)),\n" +
            "    'shadowEnabled': bool(get('decoration:shadow:enabled').get('bool', True)),\n" +
            "    'shadowRange': int(get('decoration:shadow:range').get('int', 28)),\n" +
            "    'animationsEnabled': bool(get('animations:enabled').get('bool', True)),\n" +
            "}\n" +
            "print(json.dumps(res))"
        ]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const obj = JSON.parse(text.trim());
                    if (obj && typeof obj === "object") {
                        root.gapsIn = obj.gapsIn;
                        root.gapsOut = obj.gapsOut;
                        root.borderSize = obj.borderSize;
                        root.rounding = obj.rounding;
                        root.activeOpacity = obj.activeOpacity;
                        root.inactiveOpacity = obj.inactiveOpacity;
                        root.blurEnabled = obj.blurEnabled;
                        root.blurSize = obj.blurSize;
                        root.blurPasses = obj.blurPasses;
                        root.shadowEnabled = obj.shadowEnabled;
                        root.shadowRange = obj.shadowRange;
                        root.animationsEnabled = obj.animationsEnabled;
                        root.takeSnapshot();
                        root.syncPresetBadge();
                    }
                } catch (e) {}
            }
        }
    }

    Connections {
        target: ShellState
        function onHyprTunerOpenChanged() {
            if (ShellState.hyprTunerOpen) {
                root.readLiveFromHyprland();
            }
        }
    }
}
