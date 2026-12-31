import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import "../theme"
import "../services"
import "../components"

PanelWindow {
    id: menuWin

    visible: ShellState.desktopContextMenuOpen

    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }

    color: "transparent"
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.namespace: "quickshell:desktop:contextmenu"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: ShellState.desktopContextMenuOpen ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None

    // Click anywhere outside (left or right) to close; right-click repositions
    MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        onClicked: mouse => {
            if (mouse.button === Qt.RightButton) {
                ShellState.desktopContextMenuX = mouse.x;
                ShellState.desktopContextMenuY = mouse.y;
            } else {
                ShellState.closeDesktopMenu();
            }
        }
    }

    Shortcut {
        sequence: "Escape"
        enabled: ShellState.desktopContextMenuOpen
        onActivated: ShellState.closeDesktopMenu()
    }

    readonly property real cardWidth: 256
    readonly property real clampedX: Math.max(12, Math.min(Math.max(12, menuWin.width - cardWidth - 12), ShellState.desktopContextMenuX))
    readonly property real clampedY: Math.max(56, Math.min(Math.max(56, menuWin.height - menuCard.height - 12), ShellState.desktopContextMenuY))

    Rectangle {
        id: menuCard
        x: menuWin.clampedX
        y: menuWin.clampedY
        width: menuWin.cardWidth
        height: menuCol.implicitHeight + 20
        radius: 16
        color: ShellState.appleGlassEnabled
            ? "transparent"
            : (ShellState.glassEnabled ? Qt.rgba(Theme.bgModal.r, Theme.bgModal.g, Theme.bgModal.b, 0.86) : Theme.bgModal)
        border.color: ShellState.appleGlassEnabled ? "transparent" : Theme.borderGlow
        border.width: ShellState.appleGlassEnabled ? 0 : 1

        scale: ShellState.desktopContextMenuOpen ? 1.0 : 0.94
        opacity: ShellState.desktopContextMenuOpen ? 1.0 : 0.0
        transformOrigin: Item.TopLeft

        Behavior on scale { NumberAnimation { duration: 140; easing.type: Easing.OutCubic } }
        Behavior on opacity { NumberAnimation { duration: 120 } }

        LiquidGlassSurface {
            id: menuGlass
            radius: 16
            visible: ShellState.glassEnabled && ShellState.desktopContextMenuOpen
            popupSurface: true
            accentColor: Theme.accentCyan
            showShadow: true
        }

        // Absorb clicks inside the card
        MouseArea {
            anchors.fill: parent
            acceptedButtons: Qt.LeftButton | Qt.RightButton
        }

        ColumnLayout {
            id: menuCol
            anchors.fill: parent
            anchors.margins: 10
            spacing: 4

            // Header
            RowLayout {
                Layout.fillWidth: true
                Layout.leftMargin: 6
                Layout.rightMargin: 6
                Layout.bottomMargin: 2
                spacing: 6

                Icon {
                    name: "sliders"
                    size: 12
                    color: menuGlass.adaptiveAccent(Theme.accentCyan)
                }

                Text {
                    text: "DESKTOP WIDGETS"
                    font.family: Theme.fontMono
                    font.pixelSize: 10
                    font.bold: true
                    color: menuGlass.adaptiveTextMuted
                    Layout.fillWidth: true
                }

                Text {
                    text: "ESC"
                    font.family: Theme.fontMono
                    font.pixelSize: 8
                    color: menuGlass.adaptiveTextMuted
                }
            }

            // Widget Toggle Rows
            Repeater {
                model: [
                    { key: "clock",       label: "Clock & Calendar",   icon: "clock",      accent: Theme.accentCyan,    active: ShellState.desktopClockVisible },
                    { key: "antigravity", label: "Antigravity Quota",  icon: "sparkles",   accent: Theme.accentViolet,  active: ShellState.desktopAntigravityVisible },
                    { key: "prs",         label: "Pull Requests",      icon: "code",       accent: Theme.accentEmerald, active: ShellState.desktopPullRequestsVisible },
                    { key: "jira",        label: "Jira Issues",        icon: "check",      accent: Theme.accentSky,     active: ShellState.desktopJiraVisible },
                    { key: "habits",      label: "Daily Habits",       icon: "activity",   accent: Theme.accentEmerald, active: ShellState.desktopHabitsVisible },
                    { key: "hn",          label: "Hacker News",        icon: "globe",      accent: Theme.accentAmber,   active: ShellState.desktopHnVisible },
                    { key: "focus",       label: "Focus Timer",        icon: "clock",      accent: Theme.accentCyan,    active: ShellState.desktopFocusVisible },
                    { key: "visualizer",  label: "Audio Visualizer",   icon: "music",      accent: Theme.accentViolet,  active: ShellState.desktopVisualizerVisible }
                ]

                delegate: Rectangle {
                    required property var modelData
                    Layout.fillWidth: true
                    height: 32
                    radius: 10
                    color: rowMouse.containsMouse
                        ? (menuGlass.effectiveLightBackdrop ? Qt.rgba(0.06, 0.09, 0.16, 0.10) : Qt.rgba(1, 1, 1, 0.10))
                        : "transparent"

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 8
                        anchors.rightMargin: 8
                        spacing: 8

                        Icon {
                            name: modelData.icon
                            size: 14
                            color: modelData.active
                                ? menuGlass.adaptiveAccent(modelData.accent)
                                : menuGlass.adaptiveTextMuted
                        }

                        Text {
                            text: modelData.label
                            font.family: Theme.fontFamily
                            font.pixelSize: 12
                            font.bold: modelData.active
                            color: modelData.active ? menuGlass.adaptiveTextPrimary : menuGlass.adaptiveTextSecondary
                            Layout.fillWidth: true
                            elide: Text.ElideRight
                        }

                        // Compact ON/OFF Pill
                        Rectangle {
                            width: 34
                            height: 18
                            radius: 9
                            color: modelData.active
                                ? Qt.rgba(modelData.accent.r, modelData.accent.g, modelData.accent.b, menuGlass.effectiveLightBackdrop ? 0.28 : 0.22)
                                : (menuGlass.effectiveLightBackdrop ? Qt.rgba(0.06, 0.09, 0.16, 0.10) : Qt.rgba(1, 1, 1, 0.08))
                            border.color: modelData.active
                                ? menuGlass.adaptiveAccent(modelData.accent)
                                : (menuGlass.effectiveLightBackdrop ? Qt.rgba(0.06, 0.09, 0.16, 0.20) : Qt.rgba(1, 1, 1, 0.16))
                            border.width: 1

                            Text {
                                anchors.centerIn: parent
                                text: modelData.active ? "ON" : "OFF"
                                font.family: Theme.fontMono
                                font.pixelSize: 8
                                font.bold: true
                                color: modelData.active ? menuGlass.adaptiveAccent(modelData.accent) : menuGlass.adaptiveTextMuted
                            }
                        }
                    }

                    MouseArea {
                        id: rowMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            if (modelData.key === "clock") ShellState.toggleDesktopClock();
                            else if (modelData.key === "antigravity") ShellState.toggleDesktopAntigravity();
                            else if (modelData.key === "prs") ShellState.toggleDesktopPullRequests();
                            else if (modelData.key === "jira") ShellState.toggleDesktopJira();
                            else if (modelData.key === "habits") ShellState.toggleDesktopHabits();
                            else if (modelData.key === "hn") ShellState.toggleDesktopHn();
                            else if (modelData.key === "focus") ShellState.toggleDesktopFocus();
                            else if (modelData.key === "visualizer") ShellState.toggleDesktopVisualizer();
                        }
                    }
                }
            }

            // Divider
            Rectangle {
                Layout.fillWidth: true
                Layout.topMargin: 4
                Layout.bottomMargin: 4
                height: 1
                color: menuGlass.effectiveLightBackdrop ? Qt.rgba(0.06, 0.09, 0.16, 0.14) : Qt.rgba(1, 1, 1, 0.12)
            }

            // Quick Actions
            Repeater {
                model: [
                    { id: "wp",       label: "Wallpaper & Theme",      icon: "palette",       badge: "" },
                    { id: "wallhaven",label: "Wallhaven Browser",      icon: "globe",         badge: "" },
                    { id: "depthClk", label: "Depth Clock",            icon: "clock",         badge: WallpaperService.depthClockEnabled ? "ON" : "OFF" },
                    { id: "fm",       label: "Files (Nautilus)",       icon: "folder",        badge: "" },
                    { id: "capture",  label: "Capture & Record",       icon: "image",         badge: CaptureService.isRecording ? "REC" : "" },
                    { id: "tuner",    label: "Compositor Tuner",       icon: "sliders",       badge: "" },
                    { id: "quake",    label: "Quick Shell Drawer",     icon: "terminal",      badge: "" },
                    { id: "nextWp",   label: "Next Wallpaper",         icon: "chevron-right", badge: "" },
                    { id: "parallax",   label: "3D Parallax",            icon: "layers",        badge: WallpaperService.parallaxEnabled ? "ON" : "OFF" },
                    { id: "atmosphere", label: "Atmosphere FX",          icon: "sparkles",      badge: (WallpaperService.atmosphereMode || "off").toUpperCase() },
                    { id: "lock",       label: "Lock Widgets",           icon: ShellState.widgetsLocked ? "lock" : "unlock", badge: ShellState.widgetsLocked ? "ON" : "OFF" },
                    { id: "resetPos", label: "Reset Widget Positions", icon: "refresh-cw",    badge: "" }
                ]

                delegate: Rectangle {
                    required property var modelData
                    Layout.fillWidth: true
                    height: 30
                    radius: 10
                    color: actMouse.containsMouse
                        ? (menuGlass.effectiveLightBackdrop ? Qt.rgba(0.06, 0.09, 0.16, 0.10) : Qt.rgba(1, 1, 1, 0.10))
                        : "transparent"

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 8
                        anchors.rightMargin: 8
                        spacing: 8

                        Icon {
                            name: modelData.icon
                            size: 13
                            color: actMouse.containsMouse ? menuGlass.adaptiveAccent(Theme.accentCyan) : menuGlass.adaptiveTextSecondary
                        }

                        Text {
                            text: modelData.label
                            font.family: Theme.fontFamily
                            font.pixelSize: 11
                            color: menuGlass.adaptiveTextPrimary
                            Layout.fillWidth: true
                            elide: Text.ElideRight
                        }

                        Text {
                            visible: modelData.badge.length > 0
                            text: modelData.badge
                            font.family: Theme.fontMono
                            font.pixelSize: 9
                            font.bold: true
                            color: modelData.badge === "ON" ? menuGlass.adaptiveAccent(Theme.accentEmerald) : menuGlass.adaptiveTextMuted
                        }
                    }

                    MouseArea {
                        id: actMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            if (modelData.id === "wp") {
                                ShellState.closeDesktopMenu();
                                ShellState.toggleWallpaperThemeDialog();
                            } else if (modelData.id === "wallhaven") {
                                ShellState.closeDesktopMenu();
                                ShellState.toggleWallhaven();
                            } else if (modelData.id === "depthClk") {
                                WallpaperService.toggleDepthClock();
                            } else if (modelData.id === "fm") {
                                ShellState.closeDesktopMenu();
                                Quickshell.execDetached(["nautilus"]);
                            } else if (modelData.id === "capture") {
                                ShellState.closeDesktopMenu();
                                ShellState.toggleCaptureToolbar();
                            } else if (modelData.id === "tuner") {
                                ShellState.closeDesktopMenu();
                                ShellState.toggleHyprTuner();
                            } else if (modelData.id === "quake") {
                                ShellState.closeDesktopMenu();
                                ShellState.toggleQuake();
                            } else if (modelData.id === "nextWp") {
                                WallpaperService.nextWallpaper();
                            } else if (modelData.id === "parallax") {
                                WallpaperService.toggleParallax();
                            } else if (modelData.id === "atmosphere") {
                                WallpaperService.cycleAtmosphereMode();
                            } else if (modelData.id === "lock") {
                                ShellState.toggleWidgetsLocked();
                            } else if (modelData.id === "resetPos") {
                                ShellState.resetWidgetPositions();
                                ShellState.closeDesktopMenu();
                            }
                        }
                    }
                }
            }
        }
    }
}
