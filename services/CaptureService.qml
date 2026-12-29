pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
    id: root

    // User-configurable options
    property string outputMode: "both"     // "both" | "clip" | "save"
    property int delaySeconds: 0           // 0 | 3 | 5
    property string audioMode: "off"       // "off" | "system" | "mic"

    // Live state
    property bool isRecording: false
    property int recordingSeconds: 0
    property int delayRemaining: 0
    property string pendingAction: ""
    property bool busy: false

    // Last capture preview toast
    property bool showToast: false
    property string lastCapturePath: ""
    property string lastCaptureName: ""
    property string lastCaptureType: "image" // "image" | "video" | "ocr"
    property string lastOcrPreview: ""
    property string currentRecordingPath: ""

    readonly property string homeDir: Quickshell.env("HOME") || "/home/alvin"
    readonly property string shotsDir: homeDir + "/Pictures/Screenshots"
    readonly property string recsDir: homeDir + "/Videos/Recordings"

    function timestamp() {
        const d = new Date();
        const pad = n => String(n).padStart(2, "0");
        return `${d.getFullYear()}-${pad(d.getMonth() + 1)}-${pad(d.getDate())}-${pad(d.getHours())}${pad(d.getMinutes())}${pad(d.getSeconds())}`;
    }

    function formatElapsed(sec) {
        const h = Math.floor(sec / 3600);
        const m = Math.floor((sec % 3600) / 60);
        const s = sec % 60;
        const pad = n => String(n).padStart(2, "0");
        if (h > 0) return `${h}:${pad(m)}:${pad(s)}`;
        return `${pad(m)}:${pad(s)}`;
    }

    function cycleOutputMode() {
        if (outputMode === "both") outputMode = "clip";
        else if (outputMode === "clip") outputMode = "save";
        else outputMode = "both";
    }

    function cycleDelay() {
        if (delaySeconds === 0) delaySeconds = 3;
        else if (delaySeconds === 3) delaySeconds = 5;
        else delaySeconds = 0;
    }

    function cycleAudioMode() {
        if (audioMode === "off") audioMode = "system";
        else if (audioMode === "system") audioMode = "mic";
        else audioMode = "off";
    }

    function trigger(action) {
        if (root.busy) {
            // Clear any stalled slurp / previous selection so the button never goes dead
            root.cancelPending();
            Quickshell.execDetached(["pkill", "-x", "slurp"]);
            shotProc.running = false;
            ocrProc.running = false;
            recGeomProc.running = false;
            root.busy = false;
        }
        ShellState.captureToolbarOpen = false;
        root.showToast = false;
        root.pendingAction = action;
        if (root.delaySeconds > 0 && action !== "stop") {
            root.delayRemaining = root.delaySeconds;
            delayTimer.start();
        } else {
            root.delayRemaining = 0;
            unmapDelayTimer.restart();
        }
    }

    Connections {
        target: ShellState
        function onCaptureToolbarOpenChanged() {
            if (ShellState.captureToolbarOpen && root.busy) {
                Quickshell.execDetached(["pkill", "-x", "slurp"]);
                shotProc.running = false;
                ocrProc.running = false;
                recGeomProc.running = false;
                root.busy = false;
            }
        }
    }

    function cancelPending() {
        delayTimer.stop();
        unmapDelayTimer.stop();
        root.delayRemaining = 0;
        root.pendingAction = "";
    }

    Timer {
        id: delayTimer
        interval: 1000
        repeat: true
        onTriggered: {
            root.delayRemaining -= 1;
            if (root.delayRemaining <= 0) {
                delayTimer.stop();
                unmapDelayTimer.restart();
            }
        }
    }

    Timer {
        id: unmapDelayTimer
        interval: 220
        repeat: false
        onTriggered: {
            const act = root.pendingAction;
            root.pendingAction = "";
            if (act === "region") root.executeScreenshot("region");
            else if (act === "window") root.executeScreenshot("window");
            else if (act === "screen") root.executeScreenshot("screen");
            else if (act === "ocr") root.executeOcr();
            else if (act === "recRegion") root.executeRecord("region");
            else if (act === "recScreen") root.executeRecord("screen");
        }
    }

    Timer {
        id: recClockTimer
        interval: 1000
        repeat: true
        running: root.isRecording
        onTriggered: root.recordingSeconds += 1
    }

    Timer {
        id: toastHideTimer
        interval: 6000
        repeat: false
        onTriggered: root.showToast = false
    }

    function showCaptureToast(path, type, ocrText) {
        root.lastCapturePath = path || "";
        root.lastCaptureName = path ? path.split("/").pop() : "";
        root.lastCaptureType = type || "image";
        root.lastOcrPreview = ocrText || "";
        root.showToast = true;
        toastHideTimer.restart();
    }

    function executeScreenshot(mode) {
        if (shotProc.running) return;
        const ts = root.timestamp();
        const fileName = `shot-${ts}.png`;
        const savePath = `${root.shotsDir}/${fileName}`;
        const outMode = root.outputMode;
        const cmd = [
            "bash", "-c",
            "set -o pipefail\n" +
            "SHOTS_DIR=\"$1\"; SAVE_PATH=\"$2\"; MODE=\"$3\"; OUT_MODE=\"$4\"\n" +
            "mkdir -p \"$SHOTS_DIR\"\n" +
            "TMP=\"/tmp/qs_shot_$$.png\"\n" +
            "trap 'rm -f \"$TMP\"' EXIT\n" +
            "if [ \"$MODE\" = \"region\" ]; then\n" +
            "  GEOM=$(slurp -d -b '#00000066' -c '#38bdf8ff' -s '#38bdf814' -w 2 </dev/null 2>/dev/null) || exit 2\n" +
            "  [ -z \"$GEOM\" ] && exit 2\n" +
            "  grim -g \"$GEOM\" \"$TMP\" || exit 1\n" +
            "elif [ \"$MODE\" = \"window\" ]; then\n" +
            "  MON_WS=$(hyprctl monitors -j | jq -r '.[] | select(.focused==true) | .activeWorkspace.id' | head -n1)\n" +
            "  GEOM=$(hyprctl clients -j | jq -r --arg ws \"$MON_WS\" '.[] | select(.mapped==true and .hidden==false and (.workspace.id|tostring)==$ws) | \"\\(.at[0]),\\(.at[1]) \\(.size[0])x\\(.size[1])\"' | slurp -d -b '#00000066' -c '#38bdf8ff' -s '#38bdf814' -w 2 2>/dev/null) || exit 2\n" +
            "  [ -z \"$GEOM\" ] && exit 2\n" +
            "  grim -g \"$GEOM\" \"$TMP\" || exit 1\n" +
            "else\n" +
            "  MON=$(hyprctl monitors -j | jq -r '.[] | select(.focused==true) | .name' | head -n1)\n" +
            "  if [ -n \"$MON\" ]; then grim -o \"$MON\" \"$TMP\" || exit 1; else grim \"$TMP\" || exit 1; fi\n" +
            "fi\n" +
            "SAVED=\"\"\n" +
            "if [ \"$OUT_MODE\" = \"both\" ] || [ \"$OUT_MODE\" = \"save\" ]; then\n" +
            "  cp \"$TMP\" \"$SAVE_PATH\" && SAVED=\"$SAVE_PATH\"\n" +
            "fi\n" +
            "if [ \"$OUT_MODE\" = \"both\" ] || [ \"$OUT_MODE\" = \"clip\" ]; then\n" +
            "  wl-copy --type image/png < \"$TMP\"\n" +
            "fi\n" +
            "if [ -z \"$SAVED\" ]; then\n" +
            "  cp \"$TMP\" /tmp/qs_last_shot.png && SAVED=\"/tmp/qs_last_shot.png\"\n" +
            "fi\n" +
            "printf '%s' \"$SAVED\"\n",
            "_", root.shotsDir, savePath, mode, outMode
        ];
        root.busy = true;
        shotProc.command = cmd;
        shotProc.running = true;
    }

    Process {
        id: shotProc
        running: false
        stdout: StdioCollector { id: shotOut }
        onExited: exitCode => {
            root.busy = false;
            if (exitCode === 0) {
                const path = shotOut.text.trim();
                const label = root.outputMode === "clip"
                    ? "Copied to clipboard"
                    : (root.outputMode === "save" ? "Saved screenshot" : "Saved & copied to clipboard");
                Quickshell.execDetached(["notify-send", "-a", "Antigravity Capture", label, path.split("/").pop()]);
                root.showCaptureToast(path, "image", "");
            } else if (exitCode === 1) {
                Quickshell.execDetached(["notify-send", "-a", "Antigravity Capture", "Screenshot failed", "Could not capture screen"]);
            }
        }
    }

    function executeOcr() {
        if (ocrProc.running) return;
        root.busy = true;
        ocrProc.command = [
            "bash", "-c",
            "set -o pipefail\n" +
            "TMP=\"/tmp/qs_ocr_$$.png\"\n" +
            "trap 'rm -f \"$TMP\"' EXIT\n" +
            "GEOM=$(slurp -d -b '#00000066' -c '#a78bfaff' -s '#a78bfa1a' -w 2 </dev/null 2>/dev/null) || exit 2\n" +
            "[ -z \"$GEOM\" ] && exit 2\n" +
            "grim -g \"$GEOM\" \"$TMP\" || exit 1\n" +
            "TEXT=$(tesseract \"$TMP\" - --psm 6 2>/dev/null | sed 's/[[:space:]]*$//')\n" +
            "if [ -n \"$TEXT\" ]; then\n" +
            "  printf '%s' \"$TEXT\" | wl-copy\n" +
            "  printf '%s' \"$TEXT\"\n" +
            "else\n" +
            "  exit 3\n" +
            "fi\n"
        ];
        ocrProc.running = true;
    }

    Process {
        id: ocrProc
        running: false
        stdout: StdioCollector { id: ocrOut }
        onExited: exitCode => {
            root.busy = false;
            if (exitCode === 0) {
                const txt = ocrOut.text.trim();
                const preview = txt.length > 140 ? txt.slice(0, 140) + "…" : txt;
                Quickshell.execDetached(["notify-send", "-a", "Antigravity OCR", "Text copied to clipboard", preview]);
                root.showCaptureToast("", "ocr", preview);
            } else if (exitCode === 3) {
                Quickshell.execDetached(["notify-send", "-a", "Antigravity OCR", "No text detected", "Try selecting a clearer region"]);
            }
        }
    }

    function executeRecord(mode) {
        if (root.isRecording || recGeomProc.running) return;
        const ts = root.timestamp();
        const savePath = `${root.recsDir}/rec-${ts}.mp4`;
        root.currentRecordingPath = savePath;
        root.busy = true;
        recGeomProc.command = [
            "bash", "-c",
            "mkdir -p \"$1\"\n" +
            "MODE=\"$2\"\n" +
            "if [ \"$MODE\" = \"region\" ]; then\n" +
            "  GEOM=$(slurp -d -b '#00000066' -c '#ef4444ff' -s '#ef44441a' -w 2 </dev/null 2>/dev/null) || exit 2\n" +
            "  [ -z \"$GEOM\" ] && exit 2\n" +
            "  printf 'GEOM:%s' \"$GEOM\"\n" +
            "else\n" +
            "  MON=$(hyprctl monitors -j | jq -r '.[] | select(.focused==true) | .name' | head -n1)\n" +
            "  printf 'MON:%s' \"$MON\"\n" +
            "fi\n",
            "_", root.recsDir, mode
        ];
        recGeomProc.running = true;
    }

    Process {
        id: recGeomProc
        running: false
        stdout: StdioCollector { id: recGeomOut }
        onExited: exitCode => {
            root.busy = false;
            if (exitCode !== 0) return;
            const res = recGeomOut.text.trim();
            let args = ["wf-recorder", "-f", root.currentRecordingPath, "-y"];
            if (res.startsWith("GEOM:")) {
                args.push("-g", res.slice(5));
            } else if (res.startsWith("MON:") && res.length > 4) {
                args.push("-o", res.slice(4));
            }
            if (root.audioMode === "system") {
                args.push("--audio");
            } else if (root.audioMode === "mic") {
                args = [
                    "bash", "-c",
                    "SRC=$(pactl get-default-source 2>/dev/null)\n" +
                    "if [ -n \"$SRC\" ]; then exec \"$@\" --audio=\"$SRC\"; else exec \"$@\" --audio; fi",
                    "_"
                ].concat(args);
            }
            root.recordingSeconds = 0;
            root.isRecording = true;
            recProc.command = args;
            recProc.running = true;
            Quickshell.execDetached(["notify-send", "-a", "Antigravity Capture", "Recording started", root.audioMode === "off" ? "Click REC pill to stop" : `Audio: ${root.audioMode}`]);
        }
    }

    Process {
        id: recProc
        running: false
        onExited: exitCode => {
            const wasRec = root.isRecording;
            root.isRecording = false;
            if (wasRec && root.currentRecordingPath.length > 0) {
                Quickshell.execDetached(["notify-send", "-a", "Antigravity Capture", "Recording saved", root.currentRecordingPath.split("/").pop()]);
                root.showCaptureToast(root.currentRecordingPath, "video", "");
            }
        }
    }

    function stopRecording() {
        if (!root.isRecording) return;
        // Send SIGINT so wf-recorder finalizes MP4 headers cleanly
        Quickshell.execDetached(["pkill", "-INT", "-x", "wf-recorder"]);
    }

    function copyLastCapture() {
        if (!root.lastCapturePath) return;
        if (root.lastCaptureType === "image") {
            Quickshell.execDetached(["bash", "-c", "wl-copy --type image/png < \"$1\"", "_", root.lastCapturePath]);
            Quickshell.execDetached(["notify-send", "-a", "Antigravity Capture", "Copied image to clipboard", root.lastCaptureName]);
        } else {
            Quickshell.execDetached(["wl-copy", root.lastCapturePath]);
            Quickshell.execDetached(["notify-send", "-a", "Antigravity Capture", "Copied path to clipboard", root.lastCaptureName]);
        }
    }

    function openLastCapture() {
        if (!root.lastCapturePath) return;
        Quickshell.execDetached(["xdg-open", root.lastCapturePath]);
        root.showToast = false;
    }

    function editLastCapture() {
        if (!root.lastCapturePath || root.lastCaptureType !== "image") return;
        Quickshell.execDetached([
            "bash", "-c",
            "if command -v satty >/dev/null 2>&1; then\n" +
            "  exec satty -f \"$1\"\n" +
            "elif command -v swappy >/dev/null 2>&1; then\n" +
            "  exec swappy -f \"$1\"\n" +
            "else\n" +
            "  exec xdg-open \"$1\"\n" +
            "fi",
            "_", root.lastCapturePath
        ]);
        root.showToast = false;
    }

    function openLastFolder() {
        const dir = root.lastCaptureType === "video" ? root.recsDir : root.shotsDir;
        Quickshell.execDetached(["bash", "-c", "mkdir -p \"$1\"", "_", dir]);
        FileManagerService.navigate(dir);
        ShellState.closeAll();
        ShellState.fileManagerOpen = true;
        root.showToast = false;
    }
}
