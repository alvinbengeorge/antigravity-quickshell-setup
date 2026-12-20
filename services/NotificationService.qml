pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.Notifications

Singleton {
    id: root

    property var history: []
    property var activeToasts: []
    property var mutedApps: []
    property int unreadCount: 0
    property bool dnd: false
    property real dndUntilEpoch: 0
    property int dndRemainingMinutes: 0
    property int nextToastId: 1
    property bool isLoaded: false

    // Track active DBus Notification QObjects at runtime (not persisted to disk)
    property var activeNotifMap: ({})

    property string stateDir: Quickshell.env("HOME") + "/.local/state/quickshell/user"
    property string stateFile: stateDir + "/antigravity-notifications.json"

    Timer {
        id: notifWriteTimer
        interval: 80
        repeat: false
        onTriggered: {
            if (root.isLoaded) {
                notifAdapter.dnd = root.dnd;
                notifAdapter.history = root.history;
                notifAdapter.mutedApps = root.mutedApps;
                notifFileView.writeAdapter();
            }
        }
    }

    FileView {
        id: notifFileView
        path: root.stateFile

        watchChanges: false
        onAdapterUpdated: notifWriteTimer.restart()
        onLoaded: {
            if (notifAdapter.dnd !== undefined) {
                root.dnd = notifAdapter.dnd;
            }
            if (notifAdapter.history && Array.isArray(notifAdapter.history)) {
                root.history = notifAdapter.history;
            }
            if (notifAdapter.mutedApps && Array.isArray(notifAdapter.mutedApps)) {
                root.mutedApps = notifAdapter.mutedApps;
            }
            root.isLoaded = true;
        }
        onLoadFailed: error => {
            console.log("Notification state load error:", error);
            root.isLoaded = true;
            root.saveState();
        }

        adapter: JsonAdapter {
            id: notifAdapter
            property bool dnd: false
            property var history: []
            property var mutedApps: []
        }
    }

    function saveState() {
        if (!root.isLoaded) return;
        notifAdapter.dnd = root.dnd;
        notifAdapter.history = root.history;
        notifAdapter.mutedApps = root.mutedApps;
        notifWriteTimer.restart();
    }

    NotificationServer {
        id: server
        keepOnReload: true
        actionsSupported: true
        bodyHyperlinksSupported: true
        bodyImagesSupported: true
        bodyMarkupSupported: true
        bodySupported: true
        imageSupported: true
        persistenceSupported: true

        onNotification: notification => {
            notification.tracked = true;
            root.activeNotifMap[notification.id] = notification;

            const now = new Date();
            const timeStr = Qt.formatTime(now, "HH:mm");

            const actionList = [];
            if (notification.actions) {
                for (let i = 0; i < notification.actions.length; i++) {
                    const act = notification.actions[i];
                    if (act && (act.text || act.identifier)) {
                        actionList.push({
                            "id": String(act.identifier || i),
                            "text": String(act.text || act.identifier || "Action")
                        });
                    }
                }
            }

            const item = {
                "id": notification.id,
                "appName": notification.appName || "System",
                "appIcon": notification.appIcon || "",
                "summary": notification.summary || "Notification",
                "body": notification.body || "",
                "time": timeStr,
                "urgency": notification.urgency !== undefined ? notification.urgency : 1,
                "actions": actionList
            };

            // Prepend to history, avoid duplicates
            const newHistory = [item, ...root.history.filter(h => h.id !== notification.id)];
            if (newHistory.length > 50) newHistory.pop();
            root.history = newHistory;
            root.saveState();

            // If not in Do Not Disturb and app is not muted, show toast and increment unread
            if (!root.dnd && !root.isAppMuted(item.appName)) {
                root.unreadCount++;
                root.showToast(item);
            }
        }
    }

    function showToast(item) {
        const toastItem = Object.assign({}, item, { toastUid: root.nextToastId++ });
        root.activeToasts = [...root.activeToasts, toastItem];
    }

    function dismissToast(toastUid) {
        root.activeToasts = root.activeToasts.filter(t => t.toastUid !== toastUid);
    }

    function dismissHistory(id) {
        if (root.activeNotifMap[id]) {
            try {
                root.activeNotifMap[id].dismiss();
            } catch(e) {}
            delete root.activeNotifMap[id];
        }
        root.history = root.history.filter(h => h.id !== id);
        root.saveState();
    }

    function clearAll() {
        for (let id in root.activeNotifMap) {
            try {
                root.activeNotifMap[id].dismiss();
            } catch(e) {}
        }
        root.activeNotifMap = {};
        root.history = [];
        root.activeToasts = [];
        root.unreadCount = 0;
        root.saveState();
    }

    Timer {
        id: dndCountdownTimer
        interval: 15000
        repeat: true
        running: root.dnd && root.dndUntilEpoch > 0
        onTriggered: root.updateDndCountdown()
    }

    function updateDndCountdown() {
        if (!root.dnd || root.dndUntilEpoch <= 0) {
            root.dndRemainingMinutes = 0;
            return;
        }
        const remMs = root.dndUntilEpoch - Date.now();
        if (remMs <= 0) {
            root.dnd = false;
            root.dndUntilEpoch = 0;
            root.dndRemainingMinutes = 0;
            root.saveState();
        } else {
            root.dndRemainingMinutes = Math.max(1, Math.ceil(remMs / 60000));
        }
    }

    function enableTimedDnd(minutes) {
        root.dnd = true;
        root.dndUntilEpoch = Date.now() + minutes * 60000;
        root.dndRemainingMinutes = minutes;
        root.activeToasts = [];
        root.saveState();
    }

    function toggleDnd() {
        root.dnd = !root.dnd;
        root.dndUntilEpoch = 0;
        root.dndRemainingMinutes = 0;
        if (root.dnd) {
            root.activeToasts = [];
        }
        root.saveState();
    }

    function markAllRead() {
        root.unreadCount = 0;
    }

    function hasLiveNotification(id) {
        return !!root.activeNotifMap[id];
    }

    function invokeAction(notifId, actionId, toastUid) {
        const notif = root.activeNotifMap[notifId];
        if (notif && notif.actions) {
            for (let i = 0; i < notif.actions.length; i++) {
                const act = notif.actions[i];
                if (String(act.identifier || i) === String(actionId)) {
                    try {
                        act.invoke();
                    } catch(e) {
                        console.log("Notification action invoke error:", e);
                    }
                    break;
                }
            }
        }
        if (toastUid !== undefined && toastUid !== null) {
            root.dismissToast(toastUid);
        }
    }

    function isAppMuted(appName) {
        const key = String(appName || "System").toLowerCase();
        return (root.mutedApps || []).indexOf(key) !== -1;
    }

    function toggleAppMute(appName) {
        const key = String(appName || "System").toLowerCase();
        const list = (root.mutedApps || []).slice();
        const idx = list.indexOf(key);
        if (idx >= 0) {
            list.splice(idx, 1);
        } else {
            list.push(key);
            root.activeToasts = root.activeToasts.filter(t => String(t.appName || "System").toLowerCase() !== key);
        }
        root.mutedApps = list;
        root.saveState();
    }

    function clearAppHistory(appName) {
        const key = String(appName || "System").toLowerCase();
        for (let i = 0; i < root.history.length; i++) {
            const h = root.history[i];
            if (String(h.appName || "System").toLowerCase() === key && root.activeNotifMap[h.id]) {
                try { root.activeNotifMap[h.id].dismiss(); } catch(e) {}
                delete root.activeNotifMap[h.id];
            }
        }
        root.history = root.history.filter(h => String(h.appName || "System").toLowerCase() !== key);
        root.saveState();
    }

    function copyNotification(item) {
        if (!item) return;
        const parts = [];
        if (item.summary) parts.push(item.summary);
        if (item.body) parts.push(item.body);
        const text = parts.join("\n");
        if (!text) return;
        Quickshell.execDetached(["sh", "-c", "printf '%s' \"$1\" | wl-copy", "_", text]);
    }

    readonly property var groupedHistory: {
        const groups = [];
        const byApp = {};
        const list = root.history || [];
        for (let i = 0; i < list.length; i++) {
            const item = list[i];
            const app = item.appName || "System";
            const key = app.toLowerCase();
            if (!byApp[key]) {
                byApp[key] = { appName: app, items: [], isMuted: root.isAppMuted(app) };
                groups.push(byApp[key]);
            }
            byApp[key].items.push(item);
        }
        return groups;
    }
}
