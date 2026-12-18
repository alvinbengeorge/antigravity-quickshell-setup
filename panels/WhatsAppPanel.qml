import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import Quickshell
import Quickshell.Wayland
import "../theme"
import "../services"
import "../components"

PanelWindow {
    id: waWindow

    visible: ShellState.whatsappOpen
    color: "transparent"

    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }

    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.namespace: "quickshell:whatsapp"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: ShellState.whatsappOpen ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

    property string searchFilter: ""
    property string activeTab: "all" // "all", "unread", "groups", "direct"
    property int currentIndex: 0

    readonly property color waGreen: "#25D366"
    readonly property color statusColor: {
        if (WhatsAppService.status === "ready") return waGreen;
        if (WhatsAppService.status === "qr_ready") return Theme.accentCyan;
        if (WhatsAppService.status === "reconnecting" || WhatsAppService.status === "initializing" || WhatsAppService.status === "starting" || WhatsAppService.status === "loading") return Theme.accentSky;
        if (WhatsAppService.status === "disconnected" || WhatsAppService.status === "stopped") return Theme.accentAmber;
        return Theme.accentRose;
    }

    readonly property string statusLabel: {
        if (WhatsAppService.status === "ready") return "ONLINE";
        if (WhatsAppService.status === "qr_ready") return "QR SCAN";
        if (WhatsAppService.status === "reconnecting" || WhatsAppService.status === "initializing" || WhatsAppService.status === "starting" || WhatsAppService.status === "loading") return "CONNECTING";
        if (WhatsAppService.status === "disconnecting") return "STOPPING";
        if (WhatsAppService.status === "disconnected" || WhatsAppService.status === "stopped") return "INACTIVE";
        if (WhatsAppService.status === "failed") return "FAILED";
        return "OFFLINE";
    }

    readonly property bool isChatMode: WhatsAppService.status === "ready" || WhatsAppService.status === "disconnecting"

    readonly property var filteredChats: {
        let list = WhatsAppService.chats || [];
        const q = waWindow.searchFilter.toLowerCase().trim();
        if (q.length > 0) {
            list = list.filter(c => (c.name || "").toLowerCase().includes(q) || (c.lastMessage || "").toLowerCase().includes(q));
        }
        if (waWindow.activeTab === "unread") {
            list = list.filter(c => (c.unreadCount || 0) > 0);
        } else if (waWindow.activeTab === "groups") {
            list = list.filter(c => Boolean(c.isGroup));
        } else if (waWindow.activeTab === "direct") {
            list = list.filter(c => !Boolean(c.isGroup));
        }
        return list;
    }

    readonly property var actionItems: [
        { key: "start", title: WhatsAppService.loading ? "Starting OpenWA..." : "Start OpenWA Stack", subtitle: "Launch proxy, API & MCP containers", badge: "DOCKER", icon: "▶", accent: waGreen },
        { key: "reconnect", title: "Reconnect Session", subtitle: "Resume existing WhatsApp session", badge: "SYNC", icon: "↻", accent: Theme.accentSky },
        { key: "dashboard", title: "OpenWA Dashboard", subtitle: "Manage QR & container settings", badge: "WEB", icon: "⚙", accent: Theme.accentCyan },
        { key: "web", title: "Open ZapZap", subtitle: "Launch ZapZap Desktop (Flatpak)", badge: "APP", icon: "↗", accent: waGreen },
        { key: "refresh", title: "Refresh Status", subtitle: "Poll OpenWA gateway state", badge: "POLL", icon: "⟳", accent: Theme.accentAmber }
    ]

    readonly property var arcModel: isChatMode ? filteredChats : actionItems
    readonly property var selectedItem: (arcModel && arcModel.length > 0)
        ? arcModel[Math.max(0, Math.min(arcModel.length - 1, currentIndex))]
        : null

    function executeSelected() {
        if (isChatMode) {
            if (selectedItem) {
                WhatsAppService.openZapZap();
                ShellState.whatsappOpen = false;
            }
            return;
        }
        const item = selectedItem;
        if (!item) return;
        if (item.key === "start") WhatsAppService.startGateway();
        else if (item.key === "reconnect") WhatsAppService.reconnectSession();
        else if (item.key === "dashboard") { WhatsAppService.openDashboard(); ShellState.whatsappOpen = false; }
        else if (item.key === "web") { WhatsAppService.openZapZap(); ShellState.whatsappOpen = false; }
        else if (item.key === "refresh") WhatsAppService.refresh();
    }

    onVisibleChanged: {
        if (visible) {
            searchFilter = "";
            activeTab = "all";
            currentIndex = 0;
            WhatsAppService.refresh();
            Qt.callLater(() => searchInput.forceActiveFocus());
        }
    }

    onActiveTabChanged: currentIndex = 0
    onSearchFilterChanged: currentIndex = 0

    // Backdrop scrim
    MouseArea {
        anchors.fill: parent
        onClicked: ShellState.whatsappOpen = false

        Rectangle {
            anchors.fill: parent
            color: "#000000"
            opacity: 0.62
        }
    }

    // Floating Stage
    Item {
        id: stage
        anchors.fill: parent

        Keys.onEscapePressed: ShellState.whatsappOpen = false
        Keys.onUpPressed: waWindow.currentIndex = Math.max(0, waWindow.currentIndex - 1)
        Keys.onDownPressed: waWindow.currentIndex = Math.min(Math.max(0, waWindow.arcModel.length - 1), waWindow.currentIndex + 1)

        // Wheel scroll on left arc
        MouseArea {
            x: 0
            y: 120
            width: Math.min(540, stage.width * 0.45)
            height: stage.height - 160
            acceptedButtons: Qt.NoButton
            onWheel: wheel => {
                if (wheel.angleDelta.y > 0) {
                    waWindow.currentIndex = Math.max(0, waWindow.currentIndex - 1);
                } else if (wheel.angleDelta.y < 0) {
                    waWindow.currentIndex = Math.min(Math.max(0, waWindow.arcModel.length - 1), waWindow.currentIndex + 1);
                }
            }
        }

        // ── Top Floating Search & Status Pill ───────────────────────────
        Column {
            id: topArea
            anchors.horizontalCenter: parent.horizontalCenter
            y: Math.max(58, Math.round(parent.height * 0.08))
            width: Math.min(640, parent.width - 80)
            spacing: 10

            Rectangle {
                width: parent.width
                height: 50
                radius: 25
                color: ShellState.glassEnabled ? "transparent" : Theme.bgModal
                border.color: searchInput.activeFocus ? waWindow.waGreen : (ShellState.glassEnabled ? "transparent" : Theme.borderGlow)
                border.width: searchInput.activeFocus ? 1.5 : (ShellState.glassEnabled ? 0 : 1)

                LiquidGlassSurface {
                    radius: 25
                    visible: ShellState.glassEnabled
                    popupSurface: true
                    accentColor: waWindow.statusColor
                    hovered: searchInput.activeFocus
                    showShadow: true
                }

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 16
                    anchors.rightMargin: 12
                    spacing: 10

                    Text {
                        text: "💬"
                        font.pixelSize: 15
                    }

                    TextInput {
                        id: searchInput
                        Layout.fillWidth: true
                        font.family: Theme.fontFamily
                        font.pixelSize: 13
                        color: Theme.textPrimary
                        clip: true
                        selectByMouse: true
                        onTextChanged: waWindow.searchFilter = text

                        Text {
                            text: waWindow.isChatMode ? "Search WhatsApp chats or messages..." : "WhatsApp HUD • ↑/↓ Actions • Esc Close"
                            font.family: Theme.fontFamily
                            font.pixelSize: 13
                            color: Theme.textMuted
                            visible: !searchInput.text && !searchInput.activeFocus
                        }

                        Keys.onUpPressed: waWindow.currentIndex = Math.max(0, waWindow.currentIndex - 1)
                        Keys.onDownPressed: waWindow.currentIndex = Math.min(Math.max(0, waWindow.arcModel.length - 1), waWindow.currentIndex + 1)
                        Keys.onEscapePressed: ShellState.whatsappOpen = false
                        onAccepted: waWindow.executeSelected()
                    }

                    Rectangle {
                        height: 24
                        implicitWidth: stLbl.implicitWidth + 16
                        radius: 12
                        color: Qt.alpha(waWindow.statusColor, 0.20)
                        border.color: waWindow.statusColor
                        border.width: 1

                        Text {
                            id: stLbl
                            anchors.centerIn: parent
                            text: "● " + waWindow.statusLabel
                            font.family: Theme.fontMono
                            font.pixelSize: 9
                            font.bold: true
                            color: waWindow.statusColor
                        }
                    }

                    Rectangle {
                        width: 26
                        height: 26
                        radius: 13
                        color: closeBtnMouse.containsMouse ? Theme.bgHover : "transparent"
                        Text {
                            anchors.centerIn: parent
                            text: "✕"
                            font.pixelSize: 11
                            color: Theme.textMuted
                        }
                        MouseArea {
                            id: closeBtnMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: ShellState.whatsappOpen = false
                        }
                    }
                }
            }

            // Filter / Quick Controls Chips Row
            Row {
                anchors.horizontalCenter: parent.horizontalCenter
                spacing: 8

                Repeater {
                    model: waWindow.isChatMode
                        ? [
                            { id: "all", label: "All Chats" },
                            { id: "unread", label: "Unread" + (WhatsAppService.unreadCount > 0 ? " (" + WhatsAppService.unreadCount + ")" : "") },
                            { id: "groups", label: "Groups" },
                            { id: "direct", label: "Direct" }
                        ]
                        : [
                            { id: "start", label: WhatsAppService.loading ? "Starting..." : "▶ Start OpenWA" },
                            { id: "reconnect", label: "↻ Reconnect" },
                            { id: "dashboard", label: "⚙ Dashboard" },
                            { id: "web", label: "↗ ZapZap" }
                        ]

                    delegate: Rectangle {
                        required property var modelData
                        readonly property bool isTabActive: waWindow.isChatMode && waWindow.activeTab === modelData.id
                        height: 26
                        implicitWidth: tabTxt.implicitWidth + 18
                        radius: 13
                        color: isTabActive
                            ? Qt.alpha(waWindow.waGreen, 0.22)
                            : (tabMouse.containsMouse ? Theme.bgHover : Qt.rgba(Theme.bgCard.r, Theme.bgCard.g, Theme.bgCard.b, 0.72))
                        border.color: isTabActive ? waWindow.waGreen : Theme.borderDim
                        border.width: 1

                        Text {
                            id: tabTxt
                            anchors.centerIn: parent
                            text: modelData.label
                            font.family: Theme.fontMono
                            font.pixelSize: 10
                            font.bold: isTabActive
                            color: isTabActive ? waWindow.waGreen : Theme.textSecondary
                        }

                        MouseArea {
                            id: tabMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                if (waWindow.isChatMode) {
                                    waWindow.activeTab = modelData.id;
                                } else if (modelData.id === "start") {
                                    WhatsAppService.startGateway();
                                } else if (modelData.id === "reconnect") {
                                    WhatsAppService.reconnectSession();
                                } else if (modelData.id === "dashboard") {
                                    WhatsAppService.openDashboard();
                                    ShellState.whatsappOpen = false;
                                } else if (modelData.id === "web") {
                                    WhatsAppService.openZapZap();
                                    ShellState.whatsappOpen = false;
                                }
                            }
                        }
                    }
                }
            }
        }

        // ── Centered Arc + Detail Composition (tight 24px gap) ──────────
        Item {
            id: stageGroup
            anchors.horizontalCenter: parent.horizontalCenter
            y: topArea.y + topArea.height + 24
            width: Math.min(940, parent.width - 64)
            height: Math.min(520, parent.height - y - 32)

        // ── Left Curved Arc Carousel ────────────────────────────────────
        Item {
            id: arcContainer
            x: 0
            y: 0
            width: 396
            height: parent.height

            Repeater {
                model: waWindow.arcModel

                delegate: Rectangle {
                    id: arcCard
                    required property var modelData
                    required property int index

                    readonly property int diff: index - waWindow.currentIndex
                    readonly property int absDiff: Math.abs(diff)
                    readonly property bool isSelected: diff === 0
                    readonly property color cardAccent: waWindow.isChatMode
                        ? ((modelData.unreadCount || 0) > 0 ? waWindow.waGreen : (modelData.isGroup ? Theme.accentSky : waWindow.waGreen))
                        : modelData.accent

                    visible: absDiff <= 4
                    width: 320
                    height: 64
                    radius: 16

                    readonly property real centerY: arcContainer.height * 0.5 - height * 0.5
                    y: centerY + (diff === 0 ? 0 : (diff > 0 ? 1 : -1) * (absDiff === 1 ? 78 : (absDiff === 2 ? 148 : (absDiff === 3 ? 210 : 264))))
                    x: Math.max(4, 64 - Math.pow(absDiff, 1.35) * 20)

                    scale: isSelected ? 1.04 : Math.max(0.76, 1.0 - absDiff * 0.075)
                    opacity: isSelected ? 1.0 : Math.max(0.18, 1.0 - absDiff * 0.22)
                    z: 20 - absDiff

                    Behavior on y { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
                    Behavior on x { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
                    Behavior on scale { NumberAnimation { duration: 200; easing.type: Easing.OutCubic } }
                    Behavior on opacity { NumberAnimation { duration: 200 } }

                    color: ShellState.glassEnabled
                        ? "transparent"
                        : (isSelected ? Theme.bgActive : Theme.bgModal)
                    border.color: isSelected ? cardAccent : (ShellState.glassEnabled ? "transparent" : Theme.borderDim)
                    border.width: isSelected ? 1.5 : (ShellState.glassEnabled ? 0 : 1)

                    LiquidGlassSurface {
                        radius: 16
                        visible: ShellState.glassEnabled
                        popupSurface: true
                        accentColor: cardAccent
                        hovered: isSelected || arcMouse.containsMouse
                        showShadow: isSelected
                    }

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 14
                        anchors.rightMargin: 14
                        spacing: 12

                        Rectangle {
                            width: 38
                            height: 38
                            radius: 19
                            color: Qt.alpha(cardAccent, isSelected ? 0.24 : 0.14)
                            border.color: cardAccent
                            border.width: 1

                            Text {
                                anchors.centerIn: parent
                                text: waWindow.isChatMode
                                    ? (modelData.isGroup ? "👥" : (modelData.name ? modelData.name.charAt(0).toUpperCase() : "👤"))
                                    : modelData.icon
                                font.family: Theme.fontFamily
                                font.pixelSize: 14
                                font.bold: true
                                color: cardAccent
                            }
                        }

                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 2

                            Text {
                                Layout.fillWidth: true
                                text: waWindow.isChatMode ? (modelData.name || "Unknown") : modelData.title
                                font.family: Theme.fontFamily
                                font.pixelSize: 13
                                font.bold: true
                                color: isSelected ? Theme.textPrimary : Theme.textSecondary
                                elide: Text.ElideRight
                            }

                            Text {
                                Layout.fillWidth: true
                                text: waWindow.isChatMode ? (modelData.lastMessage || "Tap to chat") : modelData.subtitle
                                font.family: Theme.fontFamily
                                font.pixelSize: 10
                                color: Theme.textMuted
                                elide: Text.ElideRight
                            }
                        }

                        Rectangle {
                            visible: waWindow.isChatMode ? ((modelData.unreadCount || 0) > 0) : true
                            height: 20
                            implicitWidth: Math.max(20, bTxt.implicitWidth + 12)
                            radius: 10
                            color: waWindow.isChatMode ? waWindow.waGreen : Qt.alpha(cardAccent, 0.16)
                            border.color: waWindow.isChatMode ? "transparent" : Qt.alpha(cardAccent, 0.45)
                            border.width: waWindow.isChatMode ? 0 : 1

                            Text {
                                id: bTxt
                                anchors.centerIn: parent
                                text: waWindow.isChatMode ? (modelData.unreadCount || "") : modelData.badge
                                font.family: Theme.fontMono
                                font.pixelSize: 9
                                font.bold: true
                                color: waWindow.isChatMode ? "#080B11" : cardAccent
                            }
                        }
                    }

                    MouseArea {
                        id: arcMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            if (waWindow.currentIndex === index) {
                                waWindow.executeSelected();
                            } else {
                                waWindow.currentIndex = index;
                            }
                        }
                    }
                }
            }
        }

        // ── Right Floating Liquid Glass Detail Pane ─────────────────────
        Rectangle {
            id: detailPane
            x: arcContainer.width + 24
            y: 12
            width: Math.max(380, stageGroup.width - x)
            height: stageGroup.height - 24
            radius: 22

            color: ShellState.glassEnabled ? "transparent" : Theme.bgModal
            border.color: ShellState.glassEnabled ? "transparent" : Theme.borderGlow
            border.width: ShellState.glassEnabled ? 0 : 1

            LiquidGlassSurface {
                radius: 22
                visible: ShellState.glassEnabled
                popupSurface: true
                accentColor: waWindow.statusColor
                showShadow: true
            }

            ColumnLayout {
                anchors.fill: parent
                anchors.margins: 24
                spacing: 16

                // Header
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 12

                    Rectangle {
                        width: 44
                        height: 44
                        radius: 22
                        color: Qt.alpha(waWindow.statusColor, 0.18)
                        border.color: waWindow.statusColor
                        border.width: 1

                        Text {
                            anchors.centerIn: parent
                            text: (waWindow.isChatMode && waWindow.selectedItem)
                                ? (waWindow.selectedItem.isGroup ? "👥" : (waWindow.selectedItem.name ? waWindow.selectedItem.name.charAt(0).toUpperCase() : "💬"))
                                : "💬"
                            font.pixelSize: 18
                            font.bold: true
                            color: waWindow.statusColor
                        }
                    }

                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 2
                        Text {
                            Layout.fillWidth: true
                            text: (waWindow.isChatMode && waWindow.selectedItem)
                                ? (waWindow.selectedItem.name || "WhatsApp Chat")
                                : (waWindow.selectedItem ? waWindow.selectedItem.title : "WhatsApp Gateway")
                            font.family: Theme.fontFamily
                            font.pixelSize: 17
                            font.bold: true
                            color: Theme.textPrimary
                            elide: Text.ElideRight
                        }
                        Text {
                            Layout.fillWidth: true
                            text: waWindow.isChatMode
                                ? (WhatsAppService.userName + " (" + (WhatsAppService.userPhone || "Connected") + ")")
                                : (waWindow.selectedItem ? waWindow.selectedItem.subtitle : "OpenWA Desktop Integration")
                            font.family: Theme.fontMono
                            font.pixelSize: 10
                            color: Theme.textMuted
                            elide: Text.ElideRight
                        }
                    }

                    Rectangle {
                        height: 32
                        implicitWidth: openBtnTxt.implicitWidth + 24
                        radius: 16
                        color: openBtnMouse.containsMouse ? waWindow.statusColor : Qt.alpha(waWindow.statusColor, 0.20)
                        border.color: waWindow.statusColor
                        border.width: 1

                        Text {
                            id: openBtnTxt
                            anchors.centerIn: parent
                            text: waWindow.isChatMode ? "↵ Open ZapZap ↗" : "↵ Execute"
                            font.family: Theme.fontFamily
                            font.pixelSize: 11
                            font.bold: true
                            color: openBtnMouse.containsMouse ? "#080B11" : Theme.textPrimary
                        }

                        MouseArea {
                            id: openBtnMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: waWindow.executeSelected()
                        }
                    }
                }

                Rectangle { Layout.fillWidth: true; height: 1; color: Theme.borderDim }

                // QR Code View when qr_ready
                Item {
                    visible: WhatsAppService.status === "qr_ready"
                    Layout.fillWidth: true
                    Layout.fillHeight: true

                    ColumnLayout {
                        anchors.centerIn: parent
                        spacing: 12

                        Rectangle {
                            Layout.alignment: Qt.AlignHCenter
                            width: 220
                            height: 220
                            radius: 16
                            color: "#FFFFFF"

                            Image {
                                anchors.fill: parent
                                anchors.margins: 12
                                source: (WhatsAppService.status === "qr_ready" && WhatsAppService.qrPath) ? ("file://" + WhatsAppService.qrPath) : ""
                                fillMode: Image.PreserveAspectFit
                                cache: false
                            }
                        }

                        Text {
                            Layout.alignment: Qt.AlignHCenter
                            text: "Scan QR code with WhatsApp on your phone"
                            font.family: Theme.fontFamily
                            font.pixelSize: 12
                            color: Theme.textSecondary
                        }
                    }
                }

                // Message / Action Preview Card when not QR
                Rectangle {
                    visible: WhatsAppService.status !== "qr_ready"
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    radius: 14
                    color: Qt.rgba(Theme.bgBase.r, Theme.bgBase.g, Theme.bgBase.b, 0.72)
                    border.color: Theme.borderDim
                    border.width: 1

                    ColumnLayout {
                        anchors.fill: parent
                        anchors.margins: 16
                        spacing: 10

                        RowLayout {
                            Layout.fillWidth: true
                            Text {
                                text: waWindow.isChatMode ? "LATEST MESSAGE PREVIEW" : "GATEWAY STATUS & ACTION"
                                font.family: Theme.fontMono
                                font.pixelSize: 9
                                font.bold: true
                                color: waWindow.statusColor
                            }
                            Item { Layout.fillWidth: true }
                            Text {
                                visible: waWindow.isChatMode && waWindow.selectedItem && (waWindow.selectedItem.timeStr || "").length > 0
                                text: (waWindow.selectedItem && waWindow.selectedItem.timeStr) ? waWindow.selectedItem.timeStr : ""
                                font.family: Theme.fontMono
                                font.pixelSize: 9
                                color: Theme.textMuted
                            }
                        }

                        ScrollView {
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            clip: true

                            Text {
                                width: parent.width - 8
                                text: waWindow.isChatMode
                                    ? ((waWindow.selectedItem && waWindow.selectedItem.lastMessage) ? waWindow.selectedItem.lastMessage : "No messages cached in preview. Press Enter to open ZapZap.")
                                    : ("Status: " + waWindow.statusLabel + "\n\n" + (waWindow.selectedItem ? waWindow.selectedItem.subtitle : "") + "\n\nPress Enter or click Execute to run this action.")
                                font.family: Theme.fontFamily
                                font.pixelSize: 13
                                color: Theme.textPrimary
                                wrapMode: Text.WordWrap
                            }
                        }
                    }
                }

                // Footer Controls
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 8

                    Text {
                        text: "↑/↓ Arc • ↵ Open • Esc Close"
                        font.family: Theme.fontMono
                        font.pixelSize: 9
                        color: Theme.textMuted
                    }

                    Item { Layout.fillWidth: true }

                    Rectangle {
                        visible: waWindow.isChatMode
                        height: 26
                        implicitWidth: discTxt.implicitWidth + 16
                        radius: 8
                        color: discMouse.containsMouse ? Qt.alpha(Theme.accentRose, 0.22) : Theme.bgPill
                        border.color: Qt.alpha(Theme.accentRose, 0.4)
                        border.width: 1

                        Text {
                            id: discTxt
                            anchors.centerIn: parent
                            text: WhatsAppService.status === "disconnecting" ? "Stopping..." : "Disconnect"
                            font.family: Theme.fontFamily
                            font.pixelSize: 10
                            color: Theme.accentRose
                        }

                        MouseArea {
                            id: discMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            enabled: WhatsAppService.status !== "disconnecting"
                            cursorShape: Qt.PointingHandCursor
                            onClicked: WhatsAppService.disconnectSession()
                        }
                    }

                    Rectangle {
                        height: 26
                        implicitWidth: refTxt.implicitWidth + 16
                        radius: 8
                        color: refMouse.containsMouse ? Theme.bgHover : Theme.bgPill
                        border.color: Theme.borderDim
                        border.width: 1

                        Text {
                            id: refTxt
                            anchors.centerIn: parent
                            text: "↻ Refresh"
                            font.family: Theme.fontFamily
                            font.pixelSize: 10
                            color: Theme.textSecondary
                        }

                        MouseArea {
                            id: refMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: WhatsAppService.refresh()
                        }
                    }
                }
            }
        }
        }
    }
}
