import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import "../theme"
import "../services"
import "../components"

PanelWindow {
    id: panelWin

    visible: ShellState.teamsOpen

    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }

    color: "transparent"
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.namespace: "quickshell:teams"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: ShellState.teamsOpen ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None

    property int selectedIndex: 0
    property string pinnedItemId: ""

    // Combine chats + utility actions in the curved-arc carousel
    readonly property var arcItems: {
        const list = [];
        const chats = TeamsService.chats || [];
        for (let i = 0; i < chats.length; i++) {
            list.push({
                kind: "chat",
                id: chats[i].id,
                title: chats[i].title || "Teams Chat",
                subtitle: chats[i].lastPreview || "",
                time: chats[i].lastTime || "",
                unread: !!chats[i].unread,
                isGroup: !!chats[i].isGroup,
                accent: chats[i].unread ? Theme.accentSky : Theme.accentViolet
            });
        }
        list.push({
            kind: "action",
            id: "renew_headless",
            title: TeamsService.refreshingAuth ? "Renewing Session..." : "Renew Session (Silent)",
            subtitle: "Refresh TEAMS_WEB_TOKEN in background",
            time: "",
            unread: false,
            isGroup: false,
            accent: Theme.accentCyan
        });
        list.push({
            kind: "action",
            id: "renew_show",
            title: "Sign In (Visible Browser)",
            subtitle: "Open interactive SSO window",
            time: "",
            unread: false,
            isGroup: false,
            accent: Theme.accentAmber
        });
        list.push({
            kind: "action",
            id: "open_lazyteams",
            title: "Open lazyteams TUI",
            subtitle: "Launch full terminal client in Kitty",
            time: "",
            unread: false,
            isGroup: false,
            accent: Theme.accentEmerald
        });
        return list;
    }

    readonly property var activeItem: (selectedIndex >= 0 && selectedIndex < arcItems.length) ? arcItems[selectedIndex] : null

    onArcItemsChanged: {
        if (pinnedItemId.length > 0) {
            for (let i = 0; i < arcItems.length; i++) {
                if (arcItems[i].id === pinnedItemId) {
                    if (selectedIndex !== i) selectedIndex = i;
                    break;
                }
            }
        }
    }

    onVisibleChanged: {
        if (visible) {
            TeamsService.refresh();
            if (activeItem && activeItem.kind === "chat") {
                pinnedItemId = activeItem.id;
                TeamsService.loadMessages(activeItem.id, activeItem.title);
            }
        }
    }

    function moveSelection(delta) {
        if (arcItems.length === 0) return;
        selectedIndex = (selectedIndex + delta + arcItems.length) % arcItems.length;
        const item = arcItems[selectedIndex];
        if (item) {
            pinnedItemId = item.id;
            if (item.kind === "chat") {
                TeamsService.loadMessages(item.id, item.title);
            }
        }
    }

    function triggerActive() {
        const item = activeItem;
        if (!item) return;
        pinnedItemId = item.id;
        if (item.kind === "chat") {
            TeamsService.loadMessages(item.id, item.title);
            replyInput.forceActiveFocus();
        } else if (item.id === "renew_headless") {
            TeamsService.renewSession(false);
        } else if (item.id === "renew_show") {
            TeamsService.renewSession(true);
        } else if (item.id === "open_lazyteams") {
            ShellState.teamsOpen = false;
            Quickshell.execDetached(["kitty", "-e", "lazyteams"]);
        }
    }

    Shortcut { sequence: "Escape"; enabled: ShellState.teamsOpen; onActivated: ShellState.teamsOpen = false }
    Shortcut { sequence: "Up"; enabled: ShellState.teamsOpen; onActivated: panelWin.moveSelection(-1) }
    Shortcut { sequence: "Down"; enabled: ShellState.teamsOpen; onActivated: panelWin.moveSelection(1) }

    // Backdrop scrim + click to close (prevents desktop widgets bleeding through)
    Rectangle {
        anchors.fill: parent
        color: Qt.rgba(0, 0, 0, 0.62)
        MouseArea {
            anchors.fill: parent
            onClicked: ShellState.teamsOpen = false
        }
    }

    // Main Centered Carousel Layout (matches Antigravity HUD)
    Item {
        anchors.centerIn: parent
        width: Math.min(960, panelWin.width - 64)
        height: 480

        // Absorb clicks inside the panel area
        MouseArea { anchors.fill: parent }

        // Top Header Pill
        Rectangle {
            id: headerPill
            anchors.top: parent.top
            anchors.horizontalCenter: parent.horizontalCenter
            height: 36
            width: hdrRow.implicitWidth + 28
            radius: 18
            color: ShellState.glassEnabled ? "transparent" : Theme.bgModal
            border.color: ShellState.glassEnabled ? "transparent" : Theme.borderGlow
            border.width: ShellState.glassEnabled ? 0 : 1

            LiquidGlassSurface {
                id: hdrGlass
                radius: 18
                visible: ShellState.glassEnabled
                popupSurface: true
                accentColor: Theme.accentSky
            }

            RowLayout {
                id: hdrRow
                anchors.centerIn: parent
                spacing: 10

                Icon { name: "message-square"; size: 13; color: hdrGlass.adaptiveAccent(Theme.accentSky) }
                Text {
                    text: "MICROSOFT TEAMS"
                    font.family: Theme.fontMono
                    font.pixelSize: 11
                    font.bold: true
                    color: hdrGlass.adaptiveTextPrimary
                }
                Text {
                    text: TeamsService.status === "ready" ? "● LIVE" : (TeamsService.status === "graph_only" ? "● GRAPH" : "● RENEW")
                    font.family: Theme.fontMono
                    font.pixelSize: 9
                    font.bold: true
                    color: TeamsService.status === "ready"
                        ? hdrGlass.adaptiveAccent(Theme.accentEmerald)
                        : hdrGlass.adaptiveAccent(Theme.accentAmber)
                }
                Text {
                    text: "↑/↓ Arc · Enter Reply · Esc Close"
                    font.family: Theme.fontMono
                    font.pixelSize: 9
                    color: hdrGlass.adaptiveTextMuted
                }
            }
        }

        // Left Curved-Arc Carousel
        Item {
            id: leftArc
            anchors.left: parent.left
            anchors.top: headerPill.bottom
            anchors.topMargin: 20
            anchors.bottom: parent.bottom
            width: 376
            clip: false

            Repeater {
                model: panelWin.arcItems
                delegate: Item {
                    required property var modelData
                    required property int index

                    readonly property int diff: index - panelWin.selectedIndex
                    readonly property int absDiff: Math.abs(diff)
                    readonly property bool isSel: diff === 0
                    readonly property real angleRad: Math.max(-1.25, Math.min(1.25, diff * 0.36))
                    readonly property real arcR: 210

                    visible: absDiff <= 3
                    width: isSel ? 320 : 292
                    height: isSel ? 62 : 52
                    x: 48 - (1.0 - Math.cos(angleRad)) * 75
                    y: (leftArc.height - height) / 2 + diff * 62
                    z: 20 - absDiff
                    scale: isSel ? 1.0 : 0.92
                    opacity: isSel ? 1.0 : (absDiff === 1 ? 0.72 : 0.42)

                    Behavior on x { NumberAnimation { duration: 170; easing.type: Easing.OutCubic } }
                    Behavior on y { NumberAnimation { duration: 170; easing.type: Easing.OutCubic } }
                    Behavior on scale { NumberAnimation { duration: 170; easing.type: Easing.OutCubic } }
                    Behavior on opacity { NumberAnimation { duration: 140 } }

                    Rectangle {
                        anchors.fill: parent
                        radius: 14
                        clip: true
                        color: ShellState.glassEnabled ? "transparent" : (isSel ? Theme.bgCard : Theme.bgSurface)
                        border.color: isSel ? modelData.accent : Theme.borderDim
                        border.width: isSel ? 1.5 : 1

                        LiquidGlassSurface {
                            id: cardGlass
                            radius: 14
                            visible: ShellState.glassEnabled
                            popupSurface: true
                            accentColor: modelData.accent
                            hovered: isSel || cardMouse.containsMouse
                        }

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: 12
                            anchors.rightMargin: 12
                            spacing: 10

                            Rectangle {
                                width: 30
                                height: 30
                                radius: 15
                                color: Qt.rgba(modelData.accent.r, modelData.accent.g, modelData.accent.b, 0.20)
                                border.color: cardGlass.adaptiveAccent(modelData.accent)
                                border.width: 1

                                Icon {
                                    anchors.centerIn: parent
                                    name: modelData.kind === "action" ? "refresh-cw" : (modelData.isGroup ? "globe" : "message-square")
                                    size: 13
                                    color: cardGlass.adaptiveAccent(modelData.accent)
                                }
                            }

                            ColumnLayout {
                                Layout.fillWidth: true
                                spacing: 2
                                Text {
                                    text: modelData.title
                                    font.family: Theme.fontFamily
                                    font.pixelSize: 12
                                    font.bold: isSel
                                    color: cardGlass.adaptiveTextPrimary
                                    elide: Text.ElideRight
                                    Layout.fillWidth: true
                                }
                                Text {
                                    text: (modelData.subtitle || " ").replace(/\s+/g, " ")
                                    font.family: Theme.fontFamily
                                    font.pixelSize: 10
                                    color: cardGlass.adaptiveTextMuted
                                    maximumLineCount: 1
                                    elide: Text.ElideRight
                                    Layout.fillWidth: true
                                }
                            }

                            Text {
                                visible: modelData.time.length > 0
                                text: modelData.time
                                font.family: Theme.fontMono
                                font.pixelSize: 9
                                color: modelData.unread ? cardGlass.adaptiveAccent(Theme.accentSky) : cardGlass.adaptiveTextMuted
                            }
                        }

                        MouseArea {
                            id: cardMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                panelWin.selectedIndex = index;
                                panelWin.triggerActive();
                            }
                        }
                    }
                }
            }
        }

        // Right Detail Pane (Chat Thread + Reply Bar)
        Rectangle {
            id: rightPane
            anchors.left: leftArc.right
            anchors.leftMargin: 16
            anchors.right: parent.right
            anchors.top: headerPill.bottom
            anchors.topMargin: 20
            anchors.bottom: parent.bottom
            radius: 18
            color: ShellState.glassEnabled ? "transparent" : Theme.bgModal
            border.color: ShellState.glassEnabled ? "transparent" : Theme.borderGlow
            border.width: ShellState.glassEnabled ? 0 : 1

            LiquidGlassSurface {
                id: paneGlass
                radius: 18
                visible: ShellState.glassEnabled
                popupSurface: true
                accentColor: panelWin.activeItem ? panelWin.activeItem.accent : Theme.accentSky
            }

            ColumnLayout {
                anchors.fill: parent
                anchors.margins: 16
                spacing: 10

                // Detail Header
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 8

                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 2
                        Text {
                            text: panelWin.activeItem ? panelWin.activeItem.title : "Microsoft Teams"
                            font.family: Theme.fontFamily
                            font.pixelSize: 15
                            font.bold: true
                            color: paneGlass.adaptiveTextPrimary
                            elide: Text.ElideRight
                            Layout.fillWidth: true
                        }
                        Text {
                            text: TeamsService.needsRefresh
                                ? "Session needs renewal to load/send messages (Graph list active)"
                                : (TeamsService.lastSync ? `Synced at ${TeamsService.lastSync}` : "Connected")
                            font.family: Theme.fontMono
                            font.pixelSize: 9
                            color: TeamsService.needsRefresh ? paneGlass.adaptiveAccent(Theme.accentAmber) : paneGlass.adaptiveTextMuted
                        }
                    }

                    // Refresh button
                    Rectangle {
                        height: 26
                        implicitWidth: refRow.implicitWidth + 14
                        radius: 13
                        color: refBtnMouse.containsMouse ? Qt.rgba(Theme.accentSky.r, Theme.accentSky.g, Theme.accentSky.b, 0.22) : Qt.rgba(1, 1, 1, 0.08)
                        border.color: Theme.borderDim
                        border.width: 1

                        RowLayout {
                            id: refRow
                            anchors.centerIn: parent
                            spacing: 5
                            Icon { name: "refresh-cw"; size: 11; color: paneGlass.adaptiveTextPrimary }
                            Text { text: "Refresh"; font.family: Theme.fontMono; font.pixelSize: 9; color: paneGlass.adaptiveTextPrimary }
                        }
                        MouseArea {
                            id: refBtnMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                TeamsService.refresh();
                                if (panelWin.activeItem && panelWin.activeItem.kind === "chat") {
                                    TeamsService.loadMessages(panelWin.activeItem.id, panelWin.activeItem.title);
                                }
                            }
                        }
                    }
                }

                // Messages List (or Action Description)
                Rectangle {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    radius: 12
                    color: Qt.rgba(0, 0, 0, 0.22)
                    border.color: Theme.borderDim
                    border.width: 1
                    clip: true

                    ListView {
                        id: msgList
                        anchors.fill: parent
                        anchors.margins: 10
                        spacing: 6
                        visible: panelWin.activeItem && panelWin.activeItem.kind === "chat" && TeamsService.messages.length > 0
                        model: TeamsService.messages
                        onCountChanged: positionViewAtEnd()

                        delegate: Rectangle {
                            required property var modelData
                            width: ListView.view.width
                            implicitHeight: msgCol.implicitHeight + 12
                            radius: 10
                            color: Qt.rgba(1, 1, 1, 0.06)
                            border.color: Theme.borderDim
                            border.width: 1

                            ColumnLayout {
                                id: msgCol
                                anchors.fill: parent
                                anchors.margins: 8
                                spacing: 2

                                RowLayout {
                                    Layout.fillWidth: true
                                    Text {
                                        text: modelData.sender
                                        font.family: Theme.fontFamily
                                        font.pixelSize: 10
                                        font.bold: true
                                        color: paneGlass.adaptiveAccent(Theme.accentSky)
                                        Layout.fillWidth: true
                                        elide: Text.ElideRight
                                    }
                                    Text {
                                        text: modelData.time
                                        font.family: Theme.fontMono
                                        font.pixelSize: 8
                                        color: paneGlass.adaptiveTextMuted
                                    }
                                }

                                Text {
                                    Layout.fillWidth: true
                                    text: modelData.content
                                    font.family: Theme.fontFamily
                                    font.pixelSize: 11
                                    color: paneGlass.adaptiveTextPrimary
                                    wrapMode: Text.Wrap
                                }
                            }
                        }
                    }

                    // Empty / Action / Renew prompt
                    ColumnLayout {
                        anchors.centerIn: parent
                        spacing: 8
                        visible: !(panelWin.activeItem && panelWin.activeItem.kind === "chat" && TeamsService.messages.length > 0)

                        Text {
                            Layout.alignment: Qt.AlignHCenter
                            text: {
                                if (TeamsService.messagesLoading) return "Loading messages...";
                                if (panelWin.activeItem && panelWin.activeItem.kind === "action") return panelWin.activeItem.subtitle;
                                if (TeamsService.needsRefresh) return "Teams web token expired.\nClick 'Renew Session (Silent)' on the left or below.";
                                return TeamsService.errorText || "No recent messages in this chat.";
                            }
                            horizontalAlignment: Text.AlignHCenter
                            font.family: Theme.fontFamily
                            font.pixelSize: 12
                            color: paneGlass.adaptiveTextSecondary
                        }

                        Rectangle {
                            Layout.alignment: Qt.AlignHCenter
                            visible: TeamsService.needsRefresh || (panelWin.activeItem && panelWin.activeItem.kind === "action")
                            height: 28
                            implicitWidth: actBtnTxt.implicitWidth + 20
                            radius: 14
                            color: Qt.rgba(Theme.accentSky.r, Theme.accentSky.g, Theme.accentSky.b, 0.24)
                            border.color: Theme.accentSky
                            border.width: 1

                            Text {
                                id: actBtnTxt
                                anchors.centerIn: parent
                                text: panelWin.activeItem && panelWin.activeItem.kind === "action"
                                    ? ("Run: " + panelWin.activeItem.title)
                                    : (TeamsService.refreshingAuth ? "Renewing..." : "Renew Session (Silent)")
                                font.family: Theme.fontMono
                                font.pixelSize: 10
                                font.bold: true
                                color: paneGlass.adaptiveTextPrimary
                            }

                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    if (panelWin.activeItem && panelWin.activeItem.kind === "action") {
                                        panelWin.triggerActive();
                                    } else {
                                        TeamsService.renewSession(false);
                                    }
                                }
                            }
                        }
                    }
                }

                // Reply Bar
                Rectangle {
                    Layout.fillWidth: true
                    height: 36
                    radius: 12
                    visible: panelWin.activeItem && panelWin.activeItem.kind === "chat"
                    color: Qt.rgba(0, 0, 0, 0.24)
                    border.color: replyInput.activeFocus ? Theme.accentSky : Theme.borderDim
                    border.width: 1

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 10
                        anchors.rightMargin: 6
                        spacing: 8

                        TextInput {
                            id: replyInput
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            verticalAlignment: TextInput.AlignVCenter
                            font.family: Theme.fontFamily
                            font.pixelSize: 11
                            color: paneGlass.adaptiveTextPrimary
                            clip: true
                            onAccepted: {
                                if (panelWin.activeItem && panelWin.activeItem.kind === "chat") {
                                    TeamsService.sendMessage(text, panelWin.activeItem.id);
                                    text = "";
                                }
                            }
                        }

                        Rectangle {
                            height: 24
                            implicitWidth: sendTxt.implicitWidth + 14
                            radius: 12
                            color: TeamsService.sending ? Theme.bgPill : Theme.accentSky

                            Text {
                                id: sendTxt
                                anchors.centerIn: parent
                                text: TeamsService.sending ? "..." : "Send"
                                font.family: Theme.fontMono
                                font.pixelSize: 10
                                font.bold: true
                                color: "#0F172A"
                            }

                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    if (panelWin.activeItem && panelWin.activeItem.kind === "chat") {
                                        TeamsService.sendMessage(replyInput.text, panelWin.activeItem.id);
                                        replyInput.text = "";
                                    }
                                }
                            }
                        }
                    }

                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        anchors.left: parent.left
                        anchors.leftMargin: 10
                        text: "Reply in Teams..."
                        font.family: Theme.fontFamily
                        font.pixelSize: 11
                        color: paneGlass.adaptiveTextMuted
                        visible: replyInput.text.length === 0
                    }
                }
            }
        }
    }
}
