pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
    id: root

    readonly property string binPath: Quickshell.env("HOME") + "/.local/bin/hyprshade"

    property var shaders: []
    property string activeShader: ""
    property bool busy: false
    readonly property bool isActive: activeShader.length > 0

    function shaderMeta(name) {
        switch (name) {
            case "night-light":
                return { label: "Night Light", desc: "~3200K warm eye-care blue-light filter", icon: "moon", accent: "amber" };
            case "blue-light-filter":
                return { label: "Blue Light Filter", desc: "Warm evening color temperature filter", icon: "moon", accent: "amber" };
            case "crt":
                return { label: "CRT Scanlines", desc: "Retro scanlines, barrel curve & chroma", icon: "monitor", accent: "cyan" };
            case "vibrance":
                return { label: "Vibrance", desc: "Boosted color saturation & contrast", icon: "sun", accent: "emerald" };
            case "grayscale":
                return { label: "Grayscale", desc: "HDR luminance monochrome reading mode", icon: "sliders", accent: "violet" };
            case "invert-colors":
                return { label: "Invert Colors", desc: "Full RGB color inversion shader", icon: "zap", accent: "rose" };
            default:
                return {
                    label: name.replace(/[-_]+/g, " ").replace(/\b\w/g, c => c.toUpperCase()),
                    desc: "Custom GLSL screen shader",
                    icon: "sparkles",
                    accent: "sky"
                };
        }
    }

    Process {
        id: lsProc
        running: false
        command: [root.binPath, "ls"]
        stdout: StdioCollector {
            id: lsCollector
            onStreamFinished: {
                const lines = lsCollector.text.split("\n");
                const seen = {};
                const list = [];
                for (let i = 0; i < lines.length; i++) {
                    const s = lines[i].replace(/^\*\s*/, "").trim();
                    if (s.length > 0 && !seen[s]) {
                        seen[s] = true;
                        list.push(s);
                    }
                }
                root.shaders = list;
            }
        }
    }

    Process {
        id: currentProc
        running: false
        command: [root.binPath, "current"]
        stdout: StdioCollector {
            id: currentCollector
            onStreamFinished: {
                root.activeShader = currentCollector.text.trim();
            }
        }
    }

    Process {
        id: actionProc
        running: false
        onExited: {
            root.busy = false;
            root.refreshCurrent();
        }
    }

    function refreshList() {
        if (!lsProc.running) {
            lsProc.running = true;
        }
    }

    function refreshCurrent() {
        if (!currentProc.running) {
            currentProc.running = true;
        }
    }

    function refresh() {
        refreshList();
        refreshCurrent();
    }

    function setShader(name) {
        if (actionProc.running) return;
        if (!name || name === root.activeShader) {
            turnOff();
            return;
        }
        root.busy = true;
        root.activeShader = name;
        actionProc.command = [root.binPath, "on", name];
        actionProc.running = true;
    }

    function turnOff() {
        if (actionProc.running) return;
        root.busy = true;
        root.activeShader = "";
        actionProc.command = [root.binPath, "off"];
        actionProc.running = true;
    }

    function toggle(name) {
        if (name && name.length > 0) {
            setShader(name);
        } else if (root.isActive) {
            turnOff();
        } else {
            setShader("night-light");
        }
    }

    Component.onCompleted: refresh()
}
