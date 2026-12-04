pragma Singleton
import QtQuick
import Quickshell

Singleton {
    id: root

    readonly property var allApps: {
        const apps = DesktopEntries.applications.values || [];
        const result = [];
        const seen = new Set();
        for (let i = 0; i < apps.length; i++) {
            const app = apps[i];
            if (!app || app.noDisplay) continue;
            if (!app.name || app.name.trim().length === 0) continue;
            // Filter duplicate names
            const key = app.name.trim().toLowerCase();
            if (seen.has(key)) continue;
            seen.add(key);
            result.push(app);
        }
        result.sort((a, b) => a.name.localeCompare(b.name));
        return result;
    }

    function search(query) {
        if (!query || query.trim().length === 0) {
            return allApps;
        }

        const raw = query.trim().toLowerCase();
        // Strip common action prefixes: "open ", "launch ", "run ", "start ", "goto ", "app "
        const stripped = raw.replace(/^(?:open|launch|run|start|goto|app)\s+/i, "").trim();

        // Targets to search against: both stripped verb query and raw query
        const targets = [stripped];
        if (raw !== stripped && raw.length > 0) {
            targets.push(raw);
        }

        const scored = [];

        for (let i = 0; i < allApps.length; i++) {
            const app = allApps[i];
            if (!app) continue;

            const name = (app.name || "").toLowerCase();
            const comment = (app.comment || "").toLowerCase();
            const generic = (app.genericName || "").toLowerCase();
            const exec = (app.execString || "").toLowerCase();
            const id = (app.id || "").toLowerCase();
            const startup = (app.startupClass || "").toLowerCase();

            let kwStr = "";
            if (Array.isArray(app.keywords)) {
                kwStr = app.keywords.join(" ").toLowerCase();
            } else if (typeof app.keywords === "string") {
                kwStr = app.keywords.toLowerCase();
            }

            let catStr = "";
            if (Array.isArray(app.categories)) {
                catStr = app.categories.join(" ").toLowerCase();
            } else if (typeof app.categories === "string") {
                catStr = app.categories.toLowerCase();
            }

            let bestScore = 0;

            for (let j = 0; j < targets.length; j++) {
                const t = targets[j];
                if (!t || t.length === 0) continue;

                let score = 0;

                // 1. Exact name match (Highest priority)
                if (name === t) {
                    score = Math.max(score, 100);
                }
                // 2. Name starts with query
                else if (name.startsWith(t)) {
                    score = Math.max(score, 85);
                }
                // 3. Any word in name starts with query
                else {
                    const words = name.split(/[\s\-_]+/);
                    for (let w = 0; w < words.length; w++) {
                        if (words[w].startsWith(t)) {
                            score = Math.max(score, 75);
                            break;
                        }
                    }
                    if (score === 0 && name.includes(t)) {
                        score = Math.max(score, 65);
                    }
                }

                // 4. Generic Name match (e.g. "Instant Messenger", "Web Browser")
                if (generic === t) {
                    score = Math.max(score, 65);
                } else if (generic.startsWith(t)) {
                    score = Math.max(score, 58);
                } else if (generic.includes(t)) {
                    score = Math.max(score, 45);
                }

                // 5. Comment / Description match (e.g. "WhatsApp Desktop for Linux")
                if (comment.length > 0) {
                    const commentWords = comment.split(/[\s\-_,.]+/);
                    for (let w = 0; w < commentWords.length; w++) {
                        if (commentWords[w].startsWith(t)) {
                            score = Math.max(score, 62);
                            break;
                        }
                    }
                    if (score < 50 && comment.includes(t)) {
                        score = Math.max(score, 50);
                    }
                }

                // 6. Keywords match (e.g. "WhatsApp;Chat;ZapZap;")
                if (kwStr.length > 0) {
                    const kwWords = kwStr.split(/[\s;,]+/);
                    for (let w = 0; w < kwWords.length; w++) {
                        if (kwWords[w].startsWith(t)) {
                            score = Math.max(score, 55);
                            break;
                        }
                    }
                    if (score < 45 && kwStr.includes(t)) {
                        score = Math.max(score, 45);
                    }
                }

                // 7. Startup Class / App ID match (e.g. "com.rtosta.zapzap" or "zapzap")
                if (startup === t || id === t) {
                    score = Math.max(score, 52);
                } else if (startup.includes(t) || id.includes(t)) {
                    score = Math.max(score, 40);
                }

                // 8. Exec string match
                if (exec.includes(t)) {
                    score = Math.max(score, 30);
                }

                // 9. Categories match
                if (catStr.includes(t)) {
                    score = Math.max(score, 20);
                }

                if (score > bestScore) {
                    bestScore = score;
                }
            }

            if (bestScore > 0) {
                scored.push({ app: app, score: bestScore });
            }
        }

        // Sort descending by score; tie-break alphabetically by name
        scored.sort((a, b) => {
            if (b.score !== a.score) return b.score - a.score;
            return a.app.name.localeCompare(b.app.name);
        });

        return scored.map(item => item.app);
    }

    function normalizeToken(s) {
        return String(s || "").toLowerCase().replace(/[^a-z0-9]/g, "");
    }

    function extractExecBinary(execString) {
        const raw = String(execString || "").trim();
        if (!raw) return "";
        // Skip env wrappers like "env FOO=bar ..." or "flatpak run <appId>"
        const parts = raw.split(/\s+/);
        for (let i = 0; i < parts.length; i++) {
            const p = parts[i];
            if (p === "env" || p.indexOf("=") !== -1) continue;
            if (p === "flatpak" && i + 2 < parts.length && parts[i + 1] === "run") {
                return parts[i + 2].toLowerCase();
            }
            const slash = p.lastIndexOf("/");
            return (slash !== -1 ? p.substring(slash + 1) : p).replace(/["']/g, "").toLowerCase();
        }
        return "";
    }

    function findRunningWindow(app) {
        if (!app || !WindowService.windows || WindowService.windows.length === 0) return null;

        const startup = (app.startupClass || "").toLowerCase().trim();
        const appId = (app.id || "").toLowerCase().replace(/\.desktop$/, "").trim();
        const appName = (app.name || "").toLowerCase().trim();
        const execBin = extractExecBinary(app.execString);

        const normStartup = normalizeToken(startup);
        const normId = normalizeToken(appId);
        const normExec = normalizeToken(execBin);
        const normName = normalizeToken(appName);

        let bestWin = null;
        let bestScore = 0;

        for (let i = 0; i < WindowService.windows.length; i++) {
            const w = WindowService.windows[i];
            if (!w || !w.address) continue;
            // Ignore hidden scratchpad unless nothing else matches
            if (w.workspace_id < 0 || w.class === "kitty-scratchpad") continue;

            const wClass = (w.class || "").toLowerCase().trim();
            const normClass = normalizeToken(wClass);

            let score = 0;
            if (startup && wClass === startup) score = 100;
            else if (appId && wClass === appId) score = 98;
            else if (execBin && wClass === execBin) score = 95;
            else if (normStartup && normClass === normStartup) score = 90;
            else if (normId && (normClass === normId || (normId.length >= 4 && normClass.indexOf(normId) !== -1) || (normClass.length >= 4 && normId.indexOf(normClass) !== -1))) score = 85;
            else if (normExec && normExec.length >= 3 && (normClass === normExec || normClass.indexOf(normExec) !== -1)) score = 80;
            else if (normName && normName.length >= 4 && normClass === normName) score = 70;

            if (score > bestScore) {
                bestScore = score;
                bestWin = w;
            }
        }

        return bestWin;
    }

    function launchOrFocus(app) {
        if (!app) return false;
        const win = findRunningWindow(app);
        if (win && win.address) {
            WindowService.focusWindow(win.address);
            return true;
        }
        app.execute();
        return false;
    }
}
