pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
    id: root

    readonly property string binPath: Quickshell.env("HOME") + "/Desktop/personal/custom_quickshell/bin/file_manager"
    readonly property string homeDir: Quickshell.env("HOME") || "/"

    property string currentPath: homeDir
    property string parentPath: "/"
    property string gitBranch: ""
    property int gitDirty: 0
    property var gitInfo: ({ is_repo: false, branch: "", ahead: 0, behind: 0, dirty: 0, staged: 0, modified: 0, untracked: 0, added: 0, deleted: 0, last_hash: "", last_msg: "", last_author: "", last_time: "" })
    property var items: []
    property bool loading: false
    property string errorText: ""
    property string toastText: ""

    property string viewMode: "list" // "list" | "grid"
    property bool showHidden: false
    property string sortBy: "name" // "name" | "size" | "mtime"

    // Copy / Cut clipboard state
    property string clipPath: ""
    property string clipMode: "" // "copy" | "move"

    // QuickLook preview state
    property bool previewOpen: false
    property string pendingPreviewPath: ""
    property var previewData: ({ ok: false, kind: "", name: "", path: "", size_str: "", content: "", truncated: false })

    readonly property var bookmarks: [
        { label: "Home",       path: homeDir,                                   icon: "folder" },
        { label: "Downloads",  path: homeDir + "/Downloads",                    icon: "arrow-down" },
        { label: "Desktop",    path: homeDir + "/Desktop",                      icon: "monitor" },
        { label: "Pictures",   path: homeDir + "/Pictures",                     icon: "image" },
        { label: "Wallpapers", path: homeDir + "/Pictures/Wallpapers",          icon: "palette" },
        { label: "Quickshell", path: homeDir + "/Desktop/personal/custom_quickshell", icon: "code" }
    ]

    function showToast(msg) {
        root.toastText = msg;
        toastTimer.restart();
    }

    Timer {
        id: toastTimer
        interval: 2200
        onTriggered: root.toastText = ""
    }

    function navigate(dirPath) {
        const target = String(dirPath || root.homeDir).trim();
        if (listProc.running) listProc.running = false;
        const args = [root.binPath, "list", target, "--sort", root.sortBy];
        if (root.showHidden) args.push("--hidden");
        root.loading = true;
        root.errorText = "";
        listProc.command = args;
        listProc.running = true;
    }

    function refresh() {
        navigate(root.currentPath);
    }

    function goUp() {
        if (root.parentPath && root.parentPath !== root.currentPath) {
            navigate(root.parentPath);
        }
    }

    function toggleHidden() {
        root.showHidden = !root.showHidden;
        refresh();
    }

    function toggleViewMode() {
        root.viewMode = (root.viewMode === "list") ? "grid" : "list";
    }

    function cycleSort() {
        const order = ["name", "mtime", "size"];
        const idx = order.indexOf(root.sortBy);
        root.sortBy = order[(idx + 1) % order.length];
        refresh();
    }

    function requestPreview(filePath) {
        const target = String(filePath);
        root.pendingPreviewPath = target;
        root.previewData = { ok: false, kind: "loading", name: target.split("/").pop(), path: target, size_str: "", mtime_str: "", ext: "", line_count: 0, content: "", truncated: false };
        if (previewProc.running) {
            previewProc.running = false;
            previewRetryTimer.mode = "preview";
            previewRetryTimer.target = target;
            previewRetryTimer.restart();
            return;
        }
        previewProc.command = [root.binPath, "preview", target];
        previewProc.running = true;
    }

    function requestDiff(filePath) {
        const target = String(filePath);
        root.pendingPreviewPath = target;
        root.previewOpen = true;
        root.previewData = { ok: false, kind: "loading", name: target.split("/").pop(), path: target, size_str: "", mtime_str: "", ext: "diff", line_count: 0, content: "", truncated: false };
        if (previewProc.running) {
            previewProc.running = false;
            previewRetryTimer.mode = "diff";
            previewRetryTimer.target = target;
            previewRetryTimer.restart();
            return;
        }
        previewProc.command = [root.binPath, "diff", target];
        previewProc.running = true;
    }

    Timer {
        id: previewRetryTimer
        interval: 20
        repeat: false
        property string mode: "preview"
        property string target: ""
        onTriggered: {
            if (target !== root.pendingPreviewPath) return;
            previewProc.command = [root.binPath, mode, target];
            previewProc.running = true;
        }
    }

    function openExternal(filePath) {
        Quickshell.execDetached([root.binPath, "open", String(filePath)]);
    }

    function copyPathToClipboard(filePath) {
        Quickshell.execDetached(["wl-copy", String(filePath)]);
        showToast("Path copied");
    }

    function openInKitty(dirPath) {
        Quickshell.execDetached(["kitty", "--directory", String(dirPath)]);
    }

    function setClip(filePath, mode) {
        root.clipPath = String(filePath);
        root.clipMode = mode;
        showToast((mode === "move" ? "Cut: " : "Copied: ") + root.clipPath.split("/").pop());
    }

    function pasteHere() {
        if (!root.clipPath || !root.clipMode) return;
        runAction([root.binPath, root.clipMode, root.clipPath, root.currentPath], true);
        if (root.clipMode === "move") {
            root.clipPath = "";
            root.clipMode = "";
        }
    }

    function mkdir(name) {
        const clean = String(name || "").trim();
        if (!clean) return;
        runAction([root.binPath, "mkdir", root.currentPath, clean], true);
    }

    function renameItem(path, newName) {
        const clean = String(newName || "").trim();
        if (!clean) return;
        runAction([root.binPath, "rename", path, clean], true);
    }

    function trashItem(path) {
        runAction([root.binPath, "trash", path], true);
    }

    function runAction(cmdArgs, shouldRefresh) {
        if (actionProc.running) actionProc.running = false;
        actionProc.shouldRefresh = shouldRefresh;
        actionProc.command = cmdArgs;
        actionProc.running = true;
    }

    Process {
        id: listProc
        running: false
        stdout: StdioCollector {
            onStreamFinished: {
                root.loading = false;
                try {
                    const data = JSON.parse(text.trim());
                    if (data && data.ok) {
                        root.currentPath = data.path || root.currentPath;
                        root.parentPath = data.parent || "/";
                        root.gitBranch = data.git_branch || "";
                        root.gitDirty = data.git_dirty || 0;
                        root.gitInfo = data.git || ({ is_repo: false });
                        root.items = data.items || [];
                        root.errorText = "";
                    } else {
                        root.errorText = (data && data.error) ? data.error : "Cannot read directory";
                    }
                } catch (e) {
                    root.errorText = "Failed to parse directory listing";
                }
            }
        }
    }

    Process {
        id: previewProc
        running: false
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const data = JSON.parse(text.trim());
                    if (data && (!root.pendingPreviewPath || data.path === root.pendingPreviewPath)) {
                        root.previewData = data;
                    }
                } catch (e) {}
            }
        }
    }

    Process {
        id: actionProc
        running: false
        property bool shouldRefresh: false
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const data = JSON.parse(text.trim());
                    if (data && data.message) root.showToast(data.message);
                } catch (e) {}
                if (actionProc.shouldRefresh) root.refresh();
            }
        }
    }
}
