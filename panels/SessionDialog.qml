import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import "../theme"
import "../services"
import "../components"

PanelWindow {
    id: sessionWindow

    visible: ShellState.sessionDialogOpen
    color: "transparent"

    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }

    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.namespace: "quickshell:session"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: ShellState.sessionDialogOpen ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

    property int selectedIndex: 0
    readonly property var actions: [
        { name: "Lock Screen", key: "L", icon: "lock", cmd: ["hyprlock"], color: Theme.accentSky, desc: "Lock display immediately with Hyprlock" },
        { name: "Sleep", key: "S", icon: "moon", cmd: ["systemctl", "suspend"], color: Theme.accentViolet, desc: "Suspend system state to RAM (low power)" },
        { name: "Logout", key: "E", icon: "log-out", cmd: ["hyprctl", "eval", "return hl.dispatch(hl.dsp.exit())"], color: Theme.accentAmber, desc: "Close Hyprland session and return to greeter" },
        { name: "Reboot", key: "R", icon: "refresh-cw", cmd: ["systemctl", "reboot"], color: Theme.accentCyan, desc: "Gracefully restart Fedora Linux" },
        { name: "Shut Down", key: "P", icon: "power", cmd: ["systemctl", "poweroff"], color: Theme.accentRose, desc: "Power off the machine completely" }
    ]
    readonly property var selectedAction: actions[Math.max(0, Math.min(actions.length - 1, selectedIndex))]

    function executeAction(cmd) {
        ShellState.sessionDialogOpen = false;
        Quickshell.execDetached(cmd);
    }

    onVisibleChanged: {
        if (visible) {
            selectedIndex = 0;
            Qt.callLater(() => sessionFocus.forceActiveFocus());
        }
    }

    // Backdrop scrim
    MouseArea {
        anchors.fill: parent
        onClicked: ShellState.sessionDialogOpen = false

        Rectangle {
            anchors.fill: parent
            color: "#000000"
            opacity: 0.64
        }
    }

    // Full-screen Floating Carousel Stage
    FocusScope {
        id: sessionFocus
        anchors.fill: parent
        focus: ShellState.sessionDialogOpen

        Keys.onEscapePressed: ShellState.sessionDialogOpen = false
        Keys.onPressed: (event) => {
            if (event.key === Qt.Key_Escape) {
                ShellState.sessionDialogOpen = false;
                event.accepted = true;
            } else if (event.key === Qt.Key_Up || event.key === Qt.Key_Left) {
                sessionWindow.selectedIndex = (sessionWindow.selectedIndex - 1 + sessionWindow.actions.length) % sessionWindow.actions.length;
                event.accepted = true;
            } else if (event.key === Qt.Key_Down || event.key === Qt.Key_Right || event.key === Qt.Key_Tab) {
                sessionWindow.selectedIndex = (sessionWindow.selectedIndex + 1) % sessionWindow.actions.length;
                event.accepted = true;
            } else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
                sessionWindow.executeAction(sessionWindow.selectedAction.cmd);
                event.accepted = true;
            } else if (event.key === Qt.Key_L) {
                sessionWindow.executeAction(["hyprlock"]);
                event.accepted = true;
            } else if (event.key === Qt.Key_S) {
                sessionWindow.executeAction(["systemctl", "suspend"]);
                event.accepted = true;
            } else if (event.key === Qt.Key_E) {
                sessionWindow.executeAction(["hyprctl", "eval", "return hl.dispatch(hl.dsp.exit())"]);
                event.accepted = true;
            } else if (event.key === Qt.Key_R) {
                sessionWindow.executeAction(["systemctl", "reboot"]);
                event.accepted = true;
            } else if (event.key === Qt.Key_P) {
                sessionWindow.executeAction(["systemctl", "poweroff"]);
                event.accepted = true;
            }
        }

        // Wheel scroll on left arc
        MouseArea {
            x: 0
            y: 100
            width: Math.min(540, sessionFocus.width * 0.45)
            height: sessionFocus.height - 140
            acceptedButtons: Qt.NoButton
            onWheel: wheel => {
                if (wheel.angleDelta.y > 0) {
                    sessionWindow.selectedIndex = Math.max(0, sessionWindow.selectedIndex - 1);
                } else if (wheel.angleDelta.y < 0) {
                    sessionWindow.selectedIndex = Math.min(sessionWindow.actions.length - 1, sessionWindow.selectedIndex + 1);
                }
            }
        }

        // Top Floating Header Pill
        Rectangle {
            id: headerPill
            anchors.horizontalCenter: parent.horizontalCenter
            y: Math.max(72, Math.round(parent.height * 0.12))
            height: 44
            width: Math.min(460, parent.width - 80)
            radius: 22
            color: ShellState.glassEnabled ? "transparent" : Theme.bgModal
            border.color: ShellState.glassEnabled ? "transparent" : Theme.borderGlow
            border.width: ShellState.glassEnabled ? 0 : 1

            LiquidGlassSurface {
                radius: 22
                visible: ShellState.glassEnabled
                popupSurface: true
                accentColor: sessionWindow.selectedAction.color
                showShadow: true
            }

            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: 18
                anchors.rightMargin: 14
                spacing: 10

                Icon {
                    name: "power"
                    size: 14
                    color: sessionWindow.selectedAction.color
                }

                Text {
                    text: "SYSTEM SESSION"
                    font.family: Theme.fontMono
                    font.pixelSize: 11
                    font.bold: true
                    color: Theme.textPrimary
                }

                Item { Layout.fillWidth: true }

                Text {
                    text: "↑/↓ Arc • ↵ Run • Esc Close"
                    font.family: Theme.fontMono
                    font.pixelSize: 9
                    color: Theme.textMuted
                }
            }
        }

        // Centered Arc + Preview Composition (tight 24px gap)
        Item {
            id: stageGroup
            anchors.horizontalCenter: parent.horizontalCenter
            y: headerPill.y + headerPill.height + 24
            width: Math.min(860, parent.width - 64)
            height: Math.min(440, parent.height - y - 40)

        // Left Curved Arc Carousel
        Item {
            id: arcContainer
            x: 0
            y: 0
            width: 376
            height: parent.height

            Repeater {
                model: sessionWindow.actions

                delegate: Rectangle {
                    id: arcCard
                    required property var modelData
                    required property int index

                    readonly property int diff: index - sessionWindow.selectedIndex
                    readonly property int absDiff: Math.abs(diff)
                    readonly property bool isSelected: diff === 0

                    visible: absDiff <= 3
                    width: 310
                    height: 68
                    radius: 16

                    readonly property real centerY: arcContainer.height * 0.5 - height * 0.5
                    y: centerY + (diff === 0 ? 0 : (diff > 0 ? 1 : -1) * (absDiff === 1 ? 86 : (absDiff === 2 ? 164 : 232)))
                    x: Math.max(4, 58 - Math.pow(absDiff, 1.35) * 20)

                    scale: isSelected ? 1.05 : Math.max(0.76, 1.0 - absDiff * 0.08)
                    opacity: isSelected ? 1.0 : Math.max(0.22, 1.0 - absDiff * 0.24)
                    z: 20 - absDiff

                    Behavior on y { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
                    Behavior on x { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
                    Behavior on scale { NumberAnimation { duration: 200; easing.type: Easing.OutCubic } }
                    Behavior on opacity { NumberAnimation { duration: 200 } }

                    color: ShellState.glassEnabled
                        ? "transparent"
                        : (isSelected ? Theme.bgActive : Theme.bgModal)
                    border.color: isSelected ? modelData.color : (ShellState.glassEnabled ? "transparent" : Theme.borderDim)
                    border.width: isSelected ? 1.5 : (ShellState.glassEnabled ? 0 : 1)

                    LiquidGlassSurface {
                        radius: 16
                        visible: ShellState.glassEnabled
                        popupSurface: true
                        accentColor: modelData.color
                        hovered: isSelected || cardMouse.containsMouse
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
                            color: Qt.rgba(modelData.color.r, modelData.color.g, modelData.color.b, isSelected ? 0.24 : 0.12)
                            border.color: Qt.rgba(modelData.color.r, modelData.color.g, modelData.color.b, 0.48)
                            border.width: 1

                            Icon {
                                anchors.centerIn: parent
                                name: modelData.icon
                                size: 17
                                color: modelData.color
                            }
                        }

                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 2
                            Text {
                                text: modelData.name
                                font.family: Theme.fontFamily
                                font.pixelSize: 13
                                font.bold: true
                                color: isSelected ? Theme.textPrimary : Theme.textSecondary
                            }
                            Text {
                                text: modelData.desc
                                font.family: Theme.fontFamily
                                font.pixelSize: 10
                                color: Theme.textMuted
                                elide: Text.ElideRight
                                Layout.fillWidth: true
                            }
                        }

                        Rectangle {
                            width: 22
                            height: 22
                            radius: 6
                            color: Theme.bgPill
                            border.color: Qt.rgba(modelData.color.r, modelData.color.g, modelData.color.b, 0.4)
                            border.width: 1

                            Text {
                                anchors.centerIn: parent
                                text: modelData.key
                                font.family: Theme.fontMono
                                font.pixelSize: 10
                                font.bold: true
                                color: modelData.color
                            }
                        }
                    }

                    MouseArea {
                        id: cardMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            if (sessionWindow.selectedIndex === index) {
                                sessionWindow.executeAction(modelData.cmd);
                            } else {
                                sessionWindow.selectedIndex = index;
                            }
                        }
                    }
                }
            }
        }

        // Right Floating Action Preview Card
        Rectangle {
            id: previewCard
            x: arcContainer.width + 24
            y: Math.max(20, (stageGroup.height - height) * 0.5)
            width: Math.max(360, stageGroup.width - x)
            height: 320
            radius: 24

            color: ShellState.glassEnabled ? "transparent" : Theme.bgModal
            border.color: ShellState.glassEnabled ? "transparent" : sessionWindow.selectedAction.color
            border.width: ShellState.glassEnabled ? 0 : 1

            LiquidGlassSurface {
                radius: 24
                visible: ShellState.glassEnabled
                popupSurface: true
                accentColor: sessionWindow.selectedAction.color
                showShadow: true
            }

            ColumnLayout {
                anchors.fill: parent
                anchors.margins: 28
                spacing: 18

                Item { Layout.fillHeight: true }

                Rectangle {
                    Layout.alignment: Qt.AlignHCenter
                    width: 72
                    height: 72
                    radius: 36
                    color: Qt.rgba(sessionWindow.selectedAction.color.r, sessionWindow.selectedAction.color.g, sessionWindow.selectedAction.color.b, 0.18)
                    border.color: sessionWindow.selectedAction.color
                    border.width: 1.5

                    Icon {
                        anchors.centerIn: parent
                        name: sessionWindow.selectedAction.icon
                        size: 32
                        color: sessionWindow.selectedAction.color
                    }
                }

                ColumnLayout {
                    Layout.fillWidth: true
                    Layout.alignment: Qt.AlignHCenter
                    spacing: 6

                    Text {
                        Layout.fillWidth: true
                        horizontalAlignment: Text.AlignHCenter
                        text: sessionWindow.selectedAction.name
                        font.family: Theme.fontFamily
                        font.pixelSize: 22
                        font.bold: true
                        color: Theme.textPrimary
                    }

                    Text {
                        Layout.fillWidth: true
                        horizontalAlignment: Text.AlignHCenter
                        text: sessionWindow.selectedAction.desc
                        font.family: Theme.fontFamily
                        font.pixelSize: 12
                        color: Theme.textMuted
                    }
                }

                Rectangle {
                    Layout.alignment: Qt.AlignHCenter
                    height: 40
                    implicitWidth: execBtnTxt.implicitWidth + 44
                    radius: 20
                    color: execMouse.containsMouse
                        ? sessionWindow.selectedAction.color
                        : Qt.rgba(sessionWindow.selectedAction.color.r, sessionWindow.selectedAction.color.g, sessionWindow.selectedAction.color.b, 0.22)
                    border.color: sessionWindow.selectedAction.color
                    border.width: 1.5

                    Text {
                        id: execBtnTxt
                        anchors.centerIn: parent
                        text: "↵  " + sessionWindow.selectedAction.name + "  [" + sessionWindow.selectedAction.key + "]"
                        font.family: Theme.fontFamily
                        font.pixelSize: 13
                        font.bold: true
                        color: execMouse.containsMouse ? Theme.textOnAccent : Theme.textPrimary
                    }

                    MouseArea {
                        id: execMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: sessionWindow.executeAction(sessionWindow.selectedAction.cmd)
                    }
                }

                Item { Layout.fillHeight: true }
            }
        }
        }
    }
}
