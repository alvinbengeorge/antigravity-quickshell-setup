pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
    id: root

    property var results: []
    property bool loading: false
    property string errorText: ""
    property string query: ""
    property string sorting: "toplist"     // "toplist" | "hot" | "date_added" | "random"
    property string categories: "110"      // General+Anime (default, SFW)
    property int page: 1
    property int lastPage: 1
    property string downloadingId: ""

    readonly property string homeDir: Quickshell.env("HOME") || "/home/alvin"
    readonly property string wpDir: homeDir + "/Pictures/Wallpapers"

    function search(q, targetPage) {
        if (q !== undefined) root.query = String(q).trim();
        if (targetPage !== undefined) root.page = Math.max(1, targetPage);
        if (fetchProc.running) fetchProc.running = false;

        root.loading = true;
        root.errorText = "";

        const encodedQ = encodeURIComponent(root.query);
        let url = "https://wallhaven.cc/api/v1/search?purity=100&atleast=1920x1080";
        url += "&sorting=" + encodeURIComponent(root.sorting);
        if (root.sorting === "toplist") url += "&topRange=1M";
        url += "&categories=" + encodeURIComponent(root.categories);
        url += "&page=" + root.page;
        if (root.query.length > 0) url += "&q=" + encodedQ;

        fetchProc.command = [
            "python3", "-c",
            "import json, sys, urllib.request\n" +
            "req = urllib.request.Request(sys.argv[1], headers={'User-Agent': 'AntigravityQuickshell/1.0'})\n" +
            "with urllib.request.urlopen(req, timeout=12) as r:\n" +
            "    raw = json.loads(r.read().decode('utf-8'))\n" +
            "data = raw.get('data', [])\n" +
            "meta = raw.get('meta', {})\n" +
            "out = []\n" +
            "for it in data:\n" +
            "    th = it.get('thumbs', {})\n" +
            "    out.append({\n" +
            "        'id': it.get('id', ''),\n" +
            "        'thumb': th.get('large') or th.get('original') or th.get('small', ''),\n" +
            "        'path': it.get('path', ''),\n" +
            "        'resolution': it.get('resolution', ''),\n" +
            "        'favorites': it.get('favorites', 0),\n" +
            "        'category': it.get('category', ''),\n" +
            "        'file_type': it.get('file_type', 'image/jpeg'),\n" +
            "        'colors': it.get('colors', [])[:4]\n" +
            "    })\n" +
            "print(json.dumps({'items': out, 'page': meta.get('current_page', 1), 'lastPage': meta.get('last_page', 1)}))",
            url
        ];
        fetchProc.running = true;
    }

    function setSorting(sortKey) {
        if (root.sorting === sortKey && root.results.length > 0) return;
        root.sorting = sortKey;
        root.search(root.query, 1);
    }

    function setCategories(catBits) {
        if (root.categories === catBits) return;
        root.categories = catBits;
        root.search(root.query, 1);
    }

    function isDownloaded(wpId) {
        const list = WallpaperService.wallpapers || [];
        const needle = "wallhaven-" + wpId;
        for (let i = 0; i < list.length; i++) {
            if (String(list[i]).indexOf(needle) !== -1) return true;
        }
        return false;
    }

    function downloadAndApply(item) {
        if (!item || !item.id || !item.path || dlProc.running) return;
        const ext = (item.file_type && item.file_type.indexOf("png") !== -1) ? "png" : "jpg";
        const dest = root.wpDir + "/wallhaven-" + item.id + "." + ext;
        root.downloadingId = item.id;
        dlProc.command = [
            "bash", "-c",
            "set -e\n" +
            "mkdir -p \"$1\"\n" +
            "if [ ! -s \"$2\" ]; then\n" +
            "  TMP=\"$2.part\"\n" +
            "  curl -fsSL -A 'AntigravityQuickshell/1.0' \"$3\" -o \"$TMP\"\n" +
            "  mv \"$TMP\" \"$2\"\n" +
            "fi\n" +
            "printf '%s' \"$2\"",
            "_", root.wpDir, dest, item.path
        ];
        dlProc.running = true;
    }

    Process {
        id: fetchProc
        running: false
        stdout: StdioCollector { id: fetchOut }
        onExited: exitCode => {
            root.loading = false;
            if (exitCode !== 0) {
                root.errorText = "Could not reach wallhaven.cc";
                return;
            }
            try {
                const parsed = JSON.parse(fetchOut.text.trim());
                root.results = Array.isArray(parsed.items) ? parsed.items : [];
                root.page = parsed.page || 1;
                root.lastPage = parsed.lastPage || 1;
            } catch (e) {
                root.errorText = "Invalid response from Wallhaven";
            }
        }
    }

    Process {
        id: dlProc
        running: false
        stdout: StdioCollector { id: dlOut }
        onExited: exitCode => {
            const wid = root.downloadingId;
            root.downloadingId = "";
            if (exitCode === 0) {
                const dest = dlOut.text.trim();
                if (dest.length > 0) {
                    WallpaperService.refreshWallpapers();
                    WallpaperService.setWallpaper(dest);
                    Quickshell.execDetached(["notify-send", "-a", "Antigravity Wallhaven", "Wallpaper Applied", dest.split("/").pop()]);
                }
            } else {
                Quickshell.execDetached(["notify-send", "-a", "Antigravity Wallhaven", "Download failed", "wallhaven-" + wid]);
            }
        }
    }

    Connections {
        target: ShellState
        function onWallhavenOpenChanged() {
            if (ShellState.wallhavenOpen && root.results.length === 0 && !root.loading) {
                root.search(root.query, 1);
            }
        }
    }
}
