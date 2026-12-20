import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import "../theme"
import "../services"
import "../components"

PanelWindow {
    id: toastWindow

    visible: NotificationService.activeToasts.length > 0
    color: "transparent"

    anchors {
        top: true
        right: true
    }

    margins {
        top: 56
        right: 18
    }

    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.namespace: "quickshell:notifications"
    WlrLayershell.layer: WlrLayer.Overlay

    implicitWidth: 380
    implicitHeight: toastCol.implicitHeight > 0 ? toastCol.implicitHeight + 4 : 0

    ColumnLayout {
        id: toastCol
        width: 380
        spacing: 10

        Repeater {
            model: NotificationService.activeToasts

            delegate: Rectangle {
                id: toastCard
                required property var modelData
                readonly property var toastItem: modelData
                Layout.fillWidth: true
                radius: Theme.cardRadius
                color: ShellState.glassEnabled ? "transparent" : Theme.bgSurfaceGlass
                border.color: ShellState.glassEnabled ? "transparent" : (modelData.urgency === 2 ? Theme.accentRose : Theme.borderGlow)
                border.width: ShellState.glassEnabled ? 0 : 1

                LiquidGlassSurface {
                    id: toastGlass
                    radius: Theme.cardRadius
                    visible: ShellState.glassEnabled
                    popupSurface: true
                    accentColor: modelData.urgency === 2 ? Theme.accentRose : Theme.accentCyan
                    showShadow: true
                }

                implicitHeight: contentCol.implicitHeight + 24

                // Auto dismiss timer
                Timer {
                    id: dismissTimer
                    interval: 5000
                    running: !toastMouse.containsMouse
                    repeat: false
                    onTriggered: {
                        NotificationService.dismissToast(modelData.toastUid);
                    }
                }

                MouseArea {
                    id: toastMouse
                    anchors.fill: parent
                    hoverEnabled: true
                }

                ColumnLayout {
                    id: contentCol
                    anchors.fill: parent
                    anchors.margins: 12
                    spacing: 6

                    // App Header
                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 8

                        // App Icon or default bell
                        Icon {
                            name: modelData.urgency === 2 ? "alert-circle" : "bell"
                            size: 14
                            color: toastGlass.adaptiveAccent(modelData.urgency === 2 ? Theme.accentRose : Theme.accentSky)
                        }

                        Text {
                            text: modelData.appName
                            font.family: Theme.fontFamily
                            font.pixelSize: 11
                            font.bold: true
                            color: toastGlass.adaptiveAccent(Theme.accentSky)
                            elide: Text.ElideRight
                            Layout.fillWidth: true
                        }

                        Text {
                            text: modelData.time
                            font.family: Theme.fontMono
                            font.pixelSize: 9
                            color: toastGlass.adaptiveTextMuted
                        }

                        // Copy button
                        Rectangle {
                            width: 18
                            height: 18
                            radius: 9
                            color: copyToastMouse.containsMouse ? Theme.bgHover : "transparent"

                            Icon {
                                anchors.centerIn: parent
                                name: "copy"
                                size: 10
                                color: copyToastMouse.containsMouse ? toastGlass.adaptiveAccent(Theme.accentCyan) : toastGlass.adaptiveTextMuted
                            }

                            MouseArea {
                                id: copyToastMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: NotificationService.copyNotification(modelData)
                            }
                        }

                        // Mute app button
                        Rectangle {
                            width: 18
                            height: 18
                            radius: 9
                            color: muteToastMouse.containsMouse ? Theme.bgHover : "transparent"

                            Icon {
                                anchors.centerIn: parent
                                name: "bell-off"
                                size: 10
                                color: muteToastMouse.containsMouse ? toastGlass.adaptiveAccent(Theme.accentAmber) : toastGlass.adaptiveTextMuted
                            }

                            MouseArea {
                                id: muteToastMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: NotificationService.toggleAppMute(modelData.appName)
                            }
                        }

                        // Close button
                        Rectangle {
                            width: 18
                            height: 18
                            radius: 9
                            color: closeMouse.containsMouse ? Theme.bgHover : "transparent"

                            Icon {
                                anchors.centerIn: parent
                                name: "x"
                                size: 10
                                color: closeMouse.containsMouse ? toastGlass.adaptiveAccent(Theme.accentRose) : toastGlass.adaptiveTextMuted
                            }

                            MouseArea {
                                id: closeMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: NotificationService.dismissToast(modelData.toastUid)
                            }
                        }
                    }

                    // Summary
                    Text {
                        Layout.fillWidth: true
                        text: modelData.summary
                        font.family: Theme.fontFamily
                        font.pixelSize: 12
                        font.bold: true
                        color: toastGlass.adaptiveTextPrimary
                        wrapMode: Text.Wrap
                        maximumLineCount: 2
                        elide: Text.ElideRight
                    }

                    // Body
                    Text {
                        Layout.fillWidth: true
                        text: modelData.body
                        font.family: Theme.fontFamily
                        font.pixelSize: 11
                        color: toastGlass.adaptiveTextSecondary
                        wrapMode: Text.Wrap
                        maximumLineCount: 3
                        elide: Text.ElideRight
                        visible: modelData.body && modelData.body.length > 0
                    }

                    // DBus Action Buttons
                    Flow {
                        Layout.fillWidth: true
                        Layout.topMargin: 2
                        spacing: 6
                        visible: !!(toastCard.toastItem.actions && toastCard.toastItem.actions.length > 0)

                        Repeater {
                            model: toastCard.toastItem.actions || []
                            delegate: Rectangle {
                                required property var modelData
                                height: 22
                                implicitWidth: actLbl.implicitWidth + 14
                                radius: 11
                                color: actMouse.containsMouse
                                    ? Qt.rgba(Theme.accentCyan.r, Theme.accentCyan.g, Theme.accentCyan.b, toastGlass.effectiveLightBackdrop ? 0.30 : 0.24)
                                    : (toastGlass.effectiveLightBackdrop ? Qt.rgba(0.06, 0.09, 0.16, 0.10) : Qt.rgba(1, 1, 1, 0.10))
                                border.color: actMouse.containsMouse
                                    ? toastGlass.adaptiveAccent(Theme.accentCyan)
                                    : (toastGlass.effectiveLightBackdrop ? Qt.rgba(0.06, 0.09, 0.16, 0.22) : Qt.rgba(1, 1, 1, 0.20))
                                border.width: 1

                                Text {
                                    id: actLbl
                                    anchors.centerIn: parent
                                    text: modelData.text
                                    font.family: Theme.fontFamily
                                    font.pixelSize: 10
                                    font.bold: true
                                    color: actMouse.containsMouse ? toastGlass.adaptiveAccent(Theme.accentCyan) : toastGlass.adaptiveTextPrimary
                                }

                                MouseArea {
                                    id: actMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: NotificationService.invokeAction(toastCard.toastItem.id, modelData.id, toastCard.toastItem.toastUid)
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
