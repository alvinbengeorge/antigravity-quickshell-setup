pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
    id: root

    property string status: "checking" // "ready", "graph_only", "expired", "unauthenticated", "checking"
    property string source: ""
    property bool needsRefresh: false
    property int unreadCount: 0
    property var chats: []
    property var messages: []
    property string selectedChatId: ""
    property string selectedChatTitle: ""
    property string lastSync: ""
    property string errorText: ""
    property bool loading: false
    property bool messagesLoading: false
    property bool sending: false
    property bool refreshingAuth: false

    readonly property string binPath: Quickshell.env("HOME") + "/Desktop/personal/custom_quickshell/bin/teams_client"
    readonly property string cachePath: Quickshell.env("HOME") + "/.local/state/quickshell/user/teams-cache.json"

    Process {
        id: cacheLoader
        running: true
        command: ["cat", root.cachePath]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const data = JSON.parse(text.trim());
                    if (data && data.status) {
                        root._applyStatus(data);
                    }
                } catch(e) {}
            }
        }
    }

    function _applyStatus(data) {
        root.status = data.status || "expired";
        root.source = data.source || "";
        root.needsRefresh = !!data.needsRefresh;
        root.unreadCount = data.unreadCount || 0;
        root.chats = Array.isArray(data.chats) ? data.chats : [];
        root.lastSync = data.lastSync || "";
        root.errorText = data.error || "";
    }

    Process {
        id: statusProc
        running: false
        command: [root.binPath, "status"]
        stdout: StdioCollector {
            onStreamFinished: {
                root.loading = false;
                try {
                    const data = JSON.parse(text.trim());
                    if (data) root._applyStatus(data);
                } catch(e) {
                    root.errorText = "Failed to parse Teams status";
                }
            }
        }
    }

    Process {
        id: msgProc
        running: false
        stdout: StdioCollector {
            onStreamFinished: {
                root.messagesLoading = false;
                try {
                    const data = JSON.parse(text.trim());
                    if (data && Array.isArray(data.messages)) {
                        root.messages = data.messages;
                    }
                    if (data && data.error) {
                        root.errorText = data.error;
                    }
                    if (data && data.needsRefresh) {
                        root.needsRefresh = true;
                    }
                } catch(e) {}
            }
        }
    }

    Process {
        id: sendProc
        running: false
        stdout: StdioCollector {
            onStreamFinished: {
                root.sending = false;
                try {
                    const data = JSON.parse(text.trim());
                    if (data && data.ok) {
                        root.loadMessages(root.selectedChatId, root.selectedChatTitle);
                        root.refresh();
                    } else if (data && data.error) {
                        root.errorText = data.error;
                    }
                } catch(e) {}
            }
        }
    }

    Process {
        id: authProc
        running: false
        stdout: StdioCollector {
            onStreamFinished: {
                root.refreshingAuth = false;
                try {
                    const data = JSON.parse(text.trim());
                    if (data && data.ok) {
                        root._applyStatus(data);
                        root.refresh();
                    } else if (data && data.error) {
                        root.errorText = data.error;
                    }
                } catch(e) {}
            }
        }
    }

    function refresh() {
        if (statusProc.running) return;
        root.loading = true;
        statusProc.running = true;
    }

    function loadMessages(chatId, chatTitle) {
        if (!chatId) return;
        root.selectedChatId = chatId;
        if (chatTitle) root.selectedChatTitle = chatTitle;
        root.messagesLoading = true;
        msgProc.running = false;
        msgProc.command = [root.binPath, "messages", chatId];
        msgProc.running = true;
    }

    function sendMessage(text, targetChatId) {
        const clean = String(text || "").trim();
        const cid = targetChatId || root.selectedChatId;
        if (!clean || !cid || sendProc.running) return;
        root.sending = true;
        sendProc.command = [root.binPath, "send", cid, clean];
        sendProc.running = true;
    }

    function renewSession(visibleBrowser) {
        if (authProc.running) return;
        root.refreshingAuth = true;
        authProc.command = [root.binPath, visibleBrowser ? "auth" : "refresh"];
        authProc.running = true;
    }

    Timer {
        interval: 45000
        running: true
        repeat: true
        triggeredOnStart: true
        onTriggered: root.refresh()
    }
}
