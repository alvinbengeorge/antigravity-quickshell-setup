import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import Quickshell
import Quickshell.Wayland
import "../theme"
import "../services"
import "../components"

PanelWindow {
    id: hudWindow

    visible: ShellState.antigravityPanelOpen
    color: "transparent"

    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }

    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.namespace: "quickshell:antigravity:hud"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: ShellState.antigravityPanelOpen ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

    property int currentIndex: 0

    function cleanDesc(d) {
        if (!d) return "";
        let s = d.split(". If on a supported")[0].split("If on a supported")[0].trim();
        if (!s.endsWith(".") && s.length > 0) s += ".";
        return s;
    }

    function cleanActivityText(txt) {
        if (!txt) return "No recent assistant output recorded yet.";
        return String(txt).replace(/\*\*/g, "").replace(/`/g, "").trim();
    }

    readonly property var arcItems: [
        {
            key: "telemetry",
            title: "Session Telemetry",
            subtitle: AntigravityService.stepCount + " steps • " + AntigravityService.contextPercent + "% ctx",
            badge: AntigravityService.isActive ? "LIVE" : "IDLE",
            icon: "✦",
            accent: Theme.accentCyan
        },
        {
            key: "quotas",
            title: "Cloud Quotas",
            subtitle: "5h: " + AntigravityService.gemini5hRemaining + "% • Wk: " + AntigravityService.geminiWeeklyRemaining + "%",
            badge: AntigravityService.gemini5hRemaining + "%",
            icon: "⚡",
            accent: Theme.accentEmerald
        },
        {
            key: "resume",
            title: "Resume Session",
            subtitle: "Continue in workspace",
            badge: "CLI",
            icon: "↺",
            accent: Theme.accentViolet
        },
        {
            key: "new",
            title: "New Session",
            subtitle: "Start fresh conversation",
            badge: "NEW",
            icon: "+",
            accent: Theme.accentSky
        },
        {
            key: "plan",
            title: "/plan",
            subtitle: "Step-by-step architecture plan",
            badge: "CMD",
            icon: "🚀",
            accent: Theme.accentViolet
        },
        {
            key: "boost",
            title: "/boost",
            subtitle: "Deep thinking & rigorous verify",
            badge: "CMD",
            icon: "⚡",
            accent: Theme.accentAmber
        },
        {
            key: "teamwork",
            title: "/teamwork",
            subtitle: "Multi-agent swarm orchestration",
            badge: "CMD",
            icon: "👥",
            accent: Theme.accentCyan
        },
        {
            key: "browser",
            title: "/browser",
            subtitle: "Web search & live browser tasks",
            badge: "CMD",
            icon: "🌐",
            accent: Theme.accentSky
        },
        {
            key: "brain",
            title: "Brain Artifacts",
            subtitle: "Open conversation brain folder",
            badge: "DIR",
            icon: "📂",
            accent: Theme.accentAmber
        },
        {
            key: "workspace",
            title: "Workspace Folder",
            subtitle: AntigravityService.defaultWorkspace,
            badge: "DIR",
            icon: "📁",
            accent: Theme.accentEmerald
        }
    ]

    readonly property var selectedItem: arcItems[Math.max(0, Math.min(arcItems.length - 1, currentIndex))]

    function executeSelected() {
        const item = hudWindow.selectedItem;
        if (!item) return;
        if (item.key === "telemetry") {
            AntigravityService.openCurrentConversation();
            ShellState.antigravityPanelOpen = false;
        } else if (item.key === "quotas") {
            AntigravityService.refresh();
        } else if (item.key === "resume") {
            AntigravityService.continueCli();
            ShellState.antigravityPanelOpen = false;
        } else if (item.key === "new") {
            AntigravityService.launchCli();
            ShellState.antigravityPanelOpen = false;
        } else if (item.key === "plan" || item.key === "boost" || item.key === "teamwork" || item.key === "browser") {
            AntigravityService.runPrompt("/" + item.key);
            ShellState.antigravityPanelOpen = false;
        } else if (item.key === "brain") {
            AntigravityService.openBrainDir();
            ShellState.antigravityPanelOpen = false;
        } else if (item.key === "workspace") {
            AntigravityService.openWorkspaceDir();
            ShellState.antigravityPanelOpen = false;
        }
    }

    onVisibleChanged: {
        if (visible) {
            currentIndex = 0;
            promptInput.text = "";
            Qt.callLater(() => promptInput.forceActiveFocus());
        }
    }

    // Full-screen backdrop scrim
    MouseArea {
        anchors.fill: parent
        onClicked: ShellState.antigravityPanelOpen = false

        Rectangle {
            anchors.fill: parent
            color: "#000000"
            opacity: 0.62
        }
    }

    // Floating Stage (no outer modal box)
    Item {
        id: stage
        anchors.fill: parent

        Keys.onEscapePressed: ShellState.antigravityPanelOpen = false
        Keys.onUpPressed: hudWindow.currentIndex = Math.max(0, hudWindow.currentIndex - 1)
        Keys.onDownPressed: hudWindow.currentIndex = Math.min(hudWindow.arcItems.length - 1, hudWindow.currentIndex + 1)

        // Wheel scroll anywhere on the left arc
        MouseArea {
            x: 0
            y: 120
            width: Math.min(540, stage.width * 0.44)
            height: stage.height - 160
            acceptedButtons: Qt.NoButton
            onWheel: wheel => {
                if (wheel.angleDelta.y > 0) {
                    hudWindow.currentIndex = Math.max(0, hudWindow.currentIndex - 1);
                } else if (wheel.angleDelta.y < 0) {
                    hudWindow.currentIndex = Math.min(hudWindow.arcItems.length - 1, hudWindow.currentIndex + 1);
                }
            }
        }

        // ── Top Floating Instruction Pill ───────────────────────────────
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
                border.color: promptInput.activeFocus ? Theme.accentCyan : (ShellState.glassEnabled ? "transparent" : Theme.borderGlow)
                border.width: promptInput.activeFocus ? 1.5 : (ShellState.glassEnabled ? 0 : 1)

                LiquidGlassSurface {
                    radius: 25
                    visible: ShellState.glassEnabled
                    popupSurface: true
                    accentColor: Theme.accentViolet
                    hovered: promptInput.activeFocus
                    showShadow: true
                }

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 16
                    anchors.rightMargin: 12
                    spacing: 10

                    Text {
                        text: "✦"
                        font.pixelSize: 16
                        color: Theme.accentViolet
                    }

                    TextInput {
                        id: promptInput
                        Layout.fillWidth: true
                        font.family: Theme.fontFamily
                        font.pixelSize: 13
                        color: Theme.textPrimary
                        clip: true
                        selectByMouse: true

                        Text {
                            text: "Instruct Antigravity (Enter to run, or ↑/↓ to browse HUD)..."
                            font.family: Theme.fontFamily
                            font.pixelSize: 13
                            color: Theme.textMuted
                            visible: !promptInput.text && !promptInput.activeFocus
                        }

                        Keys.onUpPressed: hudWindow.currentIndex = Math.max(0, hudWindow.currentIndex - 1)
                        Keys.onDownPressed: hudWindow.currentIndex = Math.min(hudWindow.arcItems.length - 1, hudWindow.currentIndex + 1)
                        Keys.onEscapePressed: ShellState.antigravityPanelOpen = false
                        onAccepted: {
                            if (promptInput.text.trim().length > 0) {
                                AntigravityService.runPrompt(promptInput.text.trim());
                                promptInput.text = "";
                                ShellState.antigravityPanelOpen = false;
                            } else {
                                hudWindow.executeSelected();
                            }
                        }
                    }

                    Rectangle {
                        height: 24
                        implicitWidth: statusPillTxt.implicitWidth + 16
                        radius: 12
                        color: AntigravityService.isActive ? Qt.rgba(Theme.accentCyan.r, Theme.accentCyan.g, Theme.accentCyan.b, 0.20) : Theme.bgPill
                        border.color: AntigravityService.isActive ? Theme.accentCyan : Theme.borderDim
                        border.width: 1

                        Text {
                            id: statusPillTxt
                            anchors.centerIn: parent
                            text: AntigravityService.isActive ? "● RUNNING" : "● IDLE"
                            font.family: Theme.fontMono
                            font.pixelSize: 9
                            font.bold: true
                            color: AntigravityService.isActive ? Theme.accentCyan : Theme.textMuted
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
                            onClicked: ShellState.antigravityPanelOpen = false
                        }
                    }
                }
            }

            // Autofill / Quick Slash Chips Row
            Row {
                anchors.horizontalCenter: parent.horizontalCenter
                spacing: 8

                Repeater {
                    model: [
                        { label: "↺ Resume", action: "resume", color: Theme.accentViolet },
                        { label: "+ New CLI", action: "new", color: Theme.accentCyan },
                        { label: "/plan", action: "fill:/plan ", color: Theme.accentSky },
                        { label: "/boost", action: "fill:/boost ", color: Theme.accentAmber },
                        { label: "/teamwork", action: "fill:/teamwork ", color: Theme.accentCyan },
                        { label: "/browser", action: "fill:/browser ", color: Theme.accentEmerald }
                    ]

                    delegate: Rectangle {
                        required property var modelData
                        height: 26
                        implicitWidth: chipTxt.implicitWidth + 18
                        radius: 13
                        color: chipMouse.containsMouse ? Qt.rgba(modelData.color.r, modelData.color.g, modelData.color.b, 0.20) : Qt.rgba(Theme.bgCard.r, Theme.bgCard.g, Theme.bgCard.b, 0.72)
                        border.color: chipMouse.containsMouse ? modelData.color : Theme.borderDim
                        border.width: 1

                        Text {
                            id: chipTxt
                            anchors.centerIn: parent
                            text: modelData.label
                            font.family: Theme.fontMono
                            font.pixelSize: 10
                            font.bold: true
                            color: chipMouse.containsMouse ? modelData.color : Theme.textSecondary
                        }

                        MouseArea {
                            id: chipMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                if (modelData.action === "resume") {
                                    AntigravityService.continueCli();
                                    ShellState.antigravityPanelOpen = false;
                                } else if (modelData.action === "new") {
                                    AntigravityService.launchCli();
                                    ShellState.antigravityPanelOpen = false;
                                } else if (modelData.action.startsWith("fill:")) {
                                    promptInput.text = modelData.action.slice(5);
                                    promptInput.forceActiveFocus();
                                }
                            }
                        }
                    }
                }
            }
        }

        // ── Centered Arc + Detail Composition (tight 28px gap) ──────────
        Item {
            id: stageGroup
            anchors.horizontalCenter: parent.horizontalCenter
            y: topArea.y + topArea.height + 24
            width: Math.min(960, parent.width - 64)
            height: Math.min(540, parent.height - y - 32)

        // ── Left Curved Arc Carousel ────────────────────────────────────
        Item {
            id: arcContainer
            x: 0
            y: 0
            width: 396
            height: parent.height

            Repeater {
                model: hudWindow.arcItems

                delegate: Rectangle {
                    id: arcCard
                    required property var modelData
                    required property int index

                    readonly property int diff: index - hudWindow.currentIndex
                    readonly property int absDiff: Math.abs(diff)
                    readonly property bool isSelected: diff === 0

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
                    border.color: isSelected ? modelData.accent : (ShellState.glassEnabled ? "transparent" : Theme.borderDim)
                    border.width: isSelected ? 1.5 : (ShellState.glassEnabled ? 0 : 1)

                    LiquidGlassSurface {
                        radius: 16
                        visible: ShellState.glassEnabled
                        popupSurface: true
                        accentColor: modelData.accent
                        hovered: isSelected || arcMouse.containsMouse
                        showShadow: isSelected
                    }

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 14
                        anchors.rightMargin: 14
                        spacing: 12

                        Rectangle {
                            width: 36
                            height: 36
                            radius: 10
                            color: Qt.rgba(modelData.accent.r, modelData.accent.g, modelData.accent.b, isSelected ? 0.22 : 0.12)
                            border.color: Qt.rgba(modelData.accent.r, modelData.accent.g, modelData.accent.b, 0.45)
                            border.width: 1

                            Text {
                                anchors.centerIn: parent
                                text: modelData.icon
                                font.pixelSize: 15
                                color: modelData.accent
                            }
                        }

                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 2

                            Text {
                                Layout.fillWidth: true
                                text: modelData.title
                                font.family: Theme.fontFamily
                                font.pixelSize: 13
                                font.bold: true
                                color: isSelected ? Theme.textPrimary : Theme.textSecondary
                                elide: Text.ElideRight
                            }

                            Text {
                                Layout.fillWidth: true
                                text: modelData.subtitle
                                font.family: Theme.fontMono
                                font.pixelSize: 10
                                color: Theme.textMuted
                                elide: Text.ElideMiddle
                            }
                        }

                        Rectangle {
                            height: 20
                            implicitWidth: badgeLbl.implicitWidth + 12
                            radius: 10
                            color: Qt.rgba(modelData.accent.r, modelData.accent.g, modelData.accent.b, 0.16)
                            border.color: Qt.rgba(modelData.accent.r, modelData.accent.g, modelData.accent.b, 0.40)
                            border.width: 1

                            Text {
                                id: badgeLbl
                                anchors.centerIn: parent
                                text: modelData.badge
                                font.family: Theme.fontMono
                                font.pixelSize: 9
                                font.bold: true
                                color: modelData.accent
                            }
                        }
                    }

                    MouseArea {
                        id: arcMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            if (hudWindow.currentIndex === index) {
                                hudWindow.executeSelected();
                            } else {
                                hudWindow.currentIndex = index;
                            }
                        }
                    }
                }
            }
        }

        // ── Right Floating Liquid Glass Detail Pane (switches per selected item) ──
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
                accentColor: hudWindow.selectedItem ? hudWindow.selectedItem.accent : Theme.accentViolet
                showShadow: true
            }

            ColumnLayout {
                anchors.fill: parent
                anchors.margins: 24
                spacing: 16

                // Detail Header
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 12

                    Rectangle {
                        width: 44
                        height: 44
                        radius: 12
                        color: Qt.rgba(hudWindow.selectedItem.accent.r, hudWindow.selectedItem.accent.g, hudWindow.selectedItem.accent.b, 0.18)
                        border.color: Qt.rgba(hudWindow.selectedItem.accent.r, hudWindow.selectedItem.accent.g, hudWindow.selectedItem.accent.b, 0.45)
                        border.width: 1

                        Text {
                            anchors.centerIn: parent
                            text: hudWindow.selectedItem.icon
                            font.pixelSize: 19
                            color: hudWindow.selectedItem.accent
                        }
                    }

                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 2
                        Text {
                            text: hudWindow.selectedItem.title
                            font.family: Theme.fontFamily
                            font.pixelSize: 18
                            font.bold: true
                            color: Theme.textPrimary
                        }
                        Text {
                            text: hudWindow.selectedItem.subtitle
                            font.family: Theme.fontMono
                            font.pixelSize: 10
                            color: Theme.textMuted
                            elide: Text.ElideMiddle
                            Layout.fillWidth: true
                        }
                    }

                    Rectangle {
                        height: 32
                        implicitWidth: runBtnLbl.implicitWidth + 24
                        radius: 16
                        color: runBtnMouse.containsMouse ? hudWindow.selectedItem.accent : Qt.rgba(hudWindow.selectedItem.accent.r, hudWindow.selectedItem.accent.g, hudWindow.selectedItem.accent.b, 0.22)
                        border.color: hudWindow.selectedItem.accent
                        border.width: 1

                        Text {
                            id: runBtnLbl
                            anchors.centerIn: parent
                            text: "↵ Execute"
                            font.family: Theme.fontFamily
                            font.pixelSize: 11
                            font.bold: true
                            color: runBtnMouse.containsMouse ? Theme.textOnAccent : Theme.textPrimary
                        }

                        MouseArea {
                            id: runBtnMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: hudWindow.executeSelected()
                        }
                    }
                }

                Rectangle { Layout.fillWidth: true; height: 1; color: Theme.borderDim }

                // ── View 1: Session Telemetry ───────────────────────────
                ColumnLayout {
                    visible: hudWindow.selectedItem.key === "telemetry"
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    spacing: 12

                    Rectangle {
                        Layout.fillWidth: true
                        implicitHeight: telemCol.implicitHeight + 22
                        radius: 14
                        color: Qt.rgba(Theme.bgCard.r, Theme.bgCard.g, Theme.bgCard.b, 0.72)
                        border.color: Theme.borderDim
                        border.width: 1

                        ColumnLayout {
                            id: telemCol
                            anchors.fill: parent
                            anchors.margins: 14
                            spacing: 9

                            RowLayout {
                                Layout.fillWidth: true
                                Text { text: "ACTIVE CONVERSATION"; font.family: Theme.fontMono; font.pixelSize: 9; color: Theme.textMuted }
                                Item { Layout.fillWidth: true }
                                Text { text: AntigravityService.latestId || "None"; font.family: Theme.fontMono; font.pixelSize: 9; color: Theme.accentSky }
                            }
                            RowLayout {
                                Layout.fillWidth: true
                                Text { text: "SESSIONS / TRAJECTORY"; font.family: Theme.fontMono; font.pixelSize: 9; color: Theme.textMuted }
                                Item { Layout.fillWidth: true }
                                Text { text: AntigravityService.conversationCount + " sessions • " + AntigravityService.stepCount + " steps"; font.family: Theme.fontMono; font.pixelSize: 9; color: Theme.accentCyan }
                            }
                            RowLayout {
                                Layout.fillWidth: true
                                Text { text: "CONTEXT USAGE"; font.family: Theme.fontMono; font.pixelSize: 9; color: Theme.textMuted }
                                Item { Layout.fillWidth: true }
                                Text {
                                    text: AntigravityService.contextTokensStr + " / 1.0M (" + AntigravityService.contextPercent + "%)"
                                    font.family: Theme.fontMono; font.pixelSize: 9; font.bold: true
                                    color: AntigravityService.contextPercent > 80 ? Theme.accentRose : (AntigravityService.contextPercent > 50 ? Theme.accentAmber : Theme.accentCyan)
                                }
                            }
                            Rectangle {
                                Layout.fillWidth: true; height: 6; radius: 3; color: Theme.bgBase
                                Rectangle {
                                    height: parent.height; radius: 3
                                    width: Math.max(4, parent.width * Math.min(1.0, AntigravityService.contextPercent / 100.0))
                                    color: AntigravityService.contextPercent > 80 ? Theme.accentRose : (AntigravityService.contextPercent > 50 ? Theme.accentAmber : Theme.accentCyan)
                                }
                            }
                        }
                    }

                    Rectangle {
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        radius: 14
                        color: Qt.rgba(Theme.bgBase.r, Theme.bgBase.g, Theme.bgBase.b, 0.72)
                        border.color: Theme.borderDim
                        border.width: 1

                        ColumnLayout {
                            anchors.fill: parent
                            anchors.margins: 14
                            spacing: 6
                            Text { text: "LATEST ACTIVITY"; font.family: Theme.fontMono; font.pixelSize: 9; font.bold: true; color: Theme.accentSky }
                            ScrollView {
                                Layout.fillWidth: true
                                Layout.fillHeight: true
                                clip: true
                                Text {
                                    width: parent.width - 8
                                    text: hudWindow.cleanActivityText(AntigravityService.lastText)
                                    font.family: Theme.fontFamily
                                    font.pixelSize: 12
                                    color: Theme.textSecondary
                                    wrapMode: Text.WordWrap
                                }
                            }
                        }
                    }
                }

                // ── View 2: Cloud Quotas ────────────────────────────────
                ColumnLayout {
                    visible: hudWindow.selectedItem.key === "quotas"
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    spacing: 14

                    Rectangle {
                        Layout.fillWidth: true
                        implicitHeight: q5hCol.implicitHeight + 28
                        radius: 14
                        color: Qt.rgba(Theme.bgCard.r, Theme.bgCard.g, Theme.bgCard.b, 0.72)
                        border.color: Theme.borderDim
                        border.width: 1

                        ColumnLayout {
                            id: q5hCol
                            anchors.fill: parent
                            anchors.margins: 16
                            spacing: 10
                            RowLayout {
                                Layout.fillWidth: true
                                Text { text: "GEMINI 5-HOUR DEMAND WINDOW"; font.family: Theme.fontMono; font.pixelSize: 10; font.bold: true; color: Theme.textPrimary }
                                Item { Layout.fillWidth: true }
                                Text {
                                    text: AntigravityService.gemini5hRemaining + "%"
                                    font.family: Theme.fontMono; font.pixelSize: 18; font.bold: true
                                    color: AntigravityService.gemini5hRemaining < 20 ? Theme.accentRose : (AntigravityService.gemini5hRemaining < 50 ? Theme.accentAmber : Theme.accentCyan)
                                }
                            }
                            Rectangle {
                                Layout.fillWidth: true; height: 10; radius: 5; color: Theme.bgBase
                                Rectangle {
                                    height: parent.height; radius: 5
                                    width: Math.max(6, parent.width * Math.min(1.0, AntigravityService.gemini5hRemaining / 100.0))
                                    color: AntigravityService.gemini5hRemaining < 20 ? Theme.accentRose : (AntigravityService.gemini5hRemaining < 50 ? Theme.accentAmber : Theme.accentCyan)
                                }
                            }
                            Text {
                                text: hudWindow.cleanDesc(AntigravityService.gemini5hDesc) || "Rolling 5-hour demand window."
                                font.family: Theme.fontFamily; font.pixelSize: 11; color: Theme.textMuted; wrapMode: Text.WordWrap; Layout.fillWidth: true
                            }
                        }
                    }

                    Rectangle {
                        Layout.fillWidth: true
                        implicitHeight: qWkCol.implicitHeight + 28
                        radius: 14
                        color: Qt.rgba(Theme.bgCard.r, Theme.bgCard.g, Theme.bgCard.b, 0.72)
                        border.color: Theme.borderDim
                        border.width: 1

                        ColumnLayout {
                            id: qWkCol
                            anchors.fill: parent
                            anchors.margins: 16
                            spacing: 10
                            RowLayout {
                                Layout.fillWidth: true
                                Text { text: "GEMINI WEEKLY TIER QUOTA"; font.family: Theme.fontMono; font.pixelSize: 10; font.bold: true; color: Theme.textPrimary }
                                Item { Layout.fillWidth: true }
                                Text {
                                    text: AntigravityService.geminiWeeklyRemaining + "%"
                                    font.family: Theme.fontMono; font.pixelSize: 18; font.bold: true
                                    color: AntigravityService.geminiWeeklyRemaining < 20 ? Theme.accentRose : (AntigravityService.geminiWeeklyRemaining < 50 ? Theme.accentAmber : Theme.accentEmerald)
                                }
                            }
                            Rectangle {
                                Layout.fillWidth: true; height: 10; radius: 5; color: Theme.bgBase
                                Rectangle {
                                    height: parent.height; radius: 5
                                    width: Math.max(6, parent.width * Math.min(1.0, AntigravityService.geminiWeeklyRemaining / 100.0))
                                    color: AntigravityService.geminiWeeklyRemaining < 20 ? Theme.accentRose : (AntigravityService.geminiWeeklyRemaining < 50 ? Theme.accentAmber : Theme.accentEmerald)
                                }
                            }
                            Text {
                                text: hudWindow.cleanDesc(AntigravityService.geminiWeeklyDesc) || "Weekly tier quota."
                                font.family: Theme.fontFamily; font.pixelSize: 11; color: Theme.textMuted; wrapMode: Text.WordWrap; Layout.fillWidth: true
                            }
                        }
                    }

                    Item { Layout.fillHeight: true }
                }

                // ── View 3: Action / Command / Directory Focus View ─────
                ColumnLayout {
                    visible: hudWindow.selectedItem.key !== "telemetry" && hudWindow.selectedItem.key !== "quotas"
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    spacing: 16

                    Item { Layout.fillHeight: true }

                    Rectangle {
                        Layout.alignment: Qt.AlignHCenter
                        width: 72
                        height: 72
                        radius: 22
                        color: Qt.rgba(hudWindow.selectedItem.accent.r, hudWindow.selectedItem.accent.g, hudWindow.selectedItem.accent.b, 0.18)
                        border.color: hudWindow.selectedItem.accent
                        border.width: 1.5

                        Text {
                            anchors.centerIn: parent
                            text: hudWindow.selectedItem.icon
                            font.pixelSize: 28
                            color: hudWindow.selectedItem.accent
                        }
                    }

                    Text {
                        Layout.alignment: Qt.AlignHCenter
                        text: hudWindow.selectedItem.title
                        font.family: Theme.fontFamily
                        font.pixelSize: 20
                        font.bold: true
                        color: Theme.textPrimary
                    }

                    Text {
                        Layout.alignment: Qt.AlignHCenter
                        Layout.fillWidth: true
                        horizontalAlignment: Text.AlignHCenter
                        wrapMode: Text.WordWrap
                        text: {
                            const k = hudWindow.selectedItem.key;
                            if (k === "resume") return "Resume your active conversation (" + (AntigravityService.latestId || "latest") + ") inside:\n" + AntigravityService.defaultWorkspace;
                            if (k === "new") return "Launch a brand new Antigravity CLI session inside:\n" + AntigravityService.defaultWorkspace;
                            if (k === "plan") return "Start a structured /plan workflow to align on architecture before writing code.";
                            if (k === "boost") return "Activate /boost for deep multi-angle reasoning and rigorous verification.";
                            if (k === "teamwork") return "Launch /teamwork to coordinate multiple specialized agents in parallel.";
                            if (k === "browser") return "Invoke /browser for live web inspection, testing, and documentation lookup.";
                            if (k === "brain") return "Open the Antigravity Brain artifacts directory for the current session.";
                            return "Open workspace directory:\n" + AntigravityService.defaultWorkspace;
                        }
                        font.family: Theme.fontFamily
                        font.pixelSize: 12
                        color: Theme.textSecondary
                    }

                    Rectangle {
                        Layout.alignment: Qt.AlignHCenter
                        height: 40
                        implicitWidth: bigExecTxt.implicitWidth + 44
                        radius: 20
                        color: bigExecMouse.containsMouse ? hudWindow.selectedItem.accent : Qt.rgba(hudWindow.selectedItem.accent.r, hudWindow.selectedItem.accent.g, hudWindow.selectedItem.accent.b, 0.22)
                        border.color: hudWindow.selectedItem.accent
                        border.width: 1.5

                        Text {
                            id: bigExecTxt
                            anchors.centerIn: parent
                            text: "↵  " + hudWindow.selectedItem.title
                            font.family: Theme.fontFamily
                            font.pixelSize: 13
                            font.bold: true
                            color: bigExecMouse.containsMouse ? Theme.textOnAccent : Theme.textPrimary
                        }

                        MouseArea {
                            id: bigExecMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: hudWindow.executeSelected()
                        }
                    }

                    Item { Layout.fillHeight: true }
                }

                // Footer Shortcuts
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 8

                    Text {
                        text: "↑/↓ Arc • ↵ Run • Esc Close"
                        font.family: Theme.fontMono
                        font.pixelSize: 9
                        color: Theme.textMuted
                    }

                    Item { Layout.fillWidth: true }

                    Rectangle {
                        height: 26
                        implicitWidth: openBrainLbl.implicitWidth + 16
                        radius: 8
                        color: openBrainMouse.containsMouse ? Theme.bgHover : Theme.bgPill
                        border.color: Theme.borderDim
                        border.width: 1
                        Text {
                            id: openBrainLbl
                            anchors.centerIn: parent
                            text: "📂 Brain Dir"
                            font.family: Theme.fontFamily
                            font.pixelSize: 10
                            color: Theme.textSecondary
                        }
                        MouseArea {
                            id: openBrainMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: AntigravityService.openBrainDir()
                        }
                    }

                    Rectangle {
                        height: 26
                        implicitWidth: openSessLbl.implicitWidth + 16
                        radius: 8
                        color: openSessMouse.containsMouse ? Theme.bgHover : Theme.bgPill
                        border.color: Theme.borderDim
                        border.width: 1
                        Text {
                            id: openSessLbl
                            anchors.centerIn: parent
                            text: "📄 Session Files"
                            font.family: Theme.fontFamily
                            font.pixelSize: 10
                            color: Theme.textSecondary
                        }
                        MouseArea {
                            id: openSessMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: AntigravityService.openCurrentConversation()
                        }
                    }
                }
            }
        }
        }
    }
}
