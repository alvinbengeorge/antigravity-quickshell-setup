import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import "../theme"
import "../services"
import "../components"

PanelWindow {
    id: tunerWin

    visible: ShellState.hyprTunerOpen
    color: "transparent"

    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }

    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.namespace: "quickshell:hyprlandtuner"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: ShellState.hyprTunerOpen ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None

    property string activeTab: "geometry" // "geometry" | "glass" | "motion"

    // Click outside drawer to close (without blocking visual preview of left tiled windows)
    MouseArea {
        anchors.fill: parent
        onClicked: ShellState.hyprTunerOpen = false
    }

    Shortcut {
        sequence: "Escape"
        enabled: ShellState.hyprTunerOpen
        onActivated: ShellState.hyprTunerOpen = false
    }

    // ── Reusable Tactile Slider Row ──────────────────────────────────────────
    component TunerSlider: ColumnLayout {
        id: sRow
        property string label: ""
        property string propKey: ""
        property real value: 0
        property real minVal: 0
        property real maxVal: 20
        property real stepVal: 1
        property real defaultVal: 0
        property string suffix: "px"
        property bool isFloat: false
        property bool dimmed: false

        Layout.fillWidth: true
        spacing: 6
        opacity: sRow.dimmed ? 0.40 : 1.0
        Behavior on opacity { NumberAnimation { duration: 140 } }

        readonly property real ratio: Math.max(0, Math.min(1, (sRow.value - sRow.minVal) / Math.max(0.0001, sRow.maxVal - sRow.minVal)))

        RowLayout {
            Layout.fillWidth: true
            spacing: 6

            Text {
                text: sRow.label
                font.family: Theme.fontFamily
                font.pixelSize: 12
                color: drawerGlass.adaptiveTextPrimary
                Layout.fillWidth: true
            }

            Rectangle {
                height: 20
                radius: 10
                implicitWidth: valTxt.implicitWidth + 14
                color: ShellState.materialEnabled
                    ? Theme.m3SurfaceHighest
                    : (drawerGlass.effectiveLightBackdrop ? Qt.rgba(0.06, 0.09, 0.16, 0.10) : Qt.rgba(1, 1, 1, 0.08))

                Text {
                    id: valTxt
                    anchors.centerIn: parent
                    text: sRow.isFloat
                        ? (Math.round(sRow.value * 100) + "%")
                        : (Math.round(sRow.value) + sRow.suffix)
                    font.family: Theme.fontMono
                    font.pixelSize: 10
                    font.bold: true
                    color: drawerGlass.adaptiveAccent(Theme.accentCyan)
                }
            }
        }

        Item {
            id: trackItem
            Layout.fillWidth: true
            height: 22

            // Track background
            Rectangle {
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                height: 6
                radius: 3
                color: drawerGlass.effectiveLightBackdrop ? Qt.rgba(0.06, 0.09, 0.16, 0.16) : Qt.rgba(1, 1, 1, 0.12)

                // Active fill
                Rectangle {
                    anchors.left: parent.left
                    anchors.top: parent.top
                    anchors.bottom: parent.bottom
                    width: Math.max(6, parent.width * sRow.ratio)
                    radius: 3
                    color: drawerGlass.adaptiveAccent(Theme.accentCyan)
                }
            }

            // Thumb
            Rectangle {
                id: thumb
                width: dragArea.pressed ? 18 : (dragArea.containsMouse ? 17 : 15)
                height: width
                radius: width / 2
                anchors.verticalCenter: parent.verticalCenter
                x: Math.max(0, Math.min(parent.width - width, (parent.width - width) * sRow.ratio))
                color: "#FFFFFF"
                border.color: drawerGlass.adaptiveAccent(Theme.accentCyan)
                border.width: 2
                Behavior on width { NumberAnimation { duration: 100 } }
            }

            MouseArea {
                id: dragArea
                anchors.fill: parent
                enabled: !sRow.dimmed
                hoverEnabled: true
                preventStealing: true
                cursorShape: Qt.PointingHandCursor

                function updateFromX(mx) {
                    const t = Math.max(0, Math.min(1, mx / Math.max(1, trackItem.width)));
                    const raw = sRow.minVal + t * (sRow.maxVal - sRow.minVal);
                    const snapped = Math.round(raw / sRow.stepVal) * sRow.stepVal;
                    const clamped = Math.max(sRow.minVal, Math.min(sRow.maxVal, snapped));
                    HyprlandTunerService.setValue(sRow.propKey, sRow.isFloat ? Number(clamped.toFixed(2)) : Math.round(clamped));
                }

                onPressed: mouse => updateFromX(mouse.x)
                onPositionChanged: mouse => { if (pressed) updateFromX(mouse.x); }
                onDoubleClicked: HyprlandTunerService.setValue(sRow.propKey, sRow.defaultVal)
            }
        }
    }

    // ── Reusable Toggle Row ──────────────────────────────────────────────────
    component TunerToggle: Rectangle {
        id: tRow
        property string label: ""
        property string subtitle: ""
        property string propKey: ""
        property bool checked: false

        Layout.fillWidth: true
        height: subtitle.length > 0 ? 48 : 38
        radius: ShellState.materialEnabled ? Theme.m3RadiusInner : 12
        color: tMouse.containsMouse
            ? (ShellState.materialEnabled ? Theme.m3SurfaceHighest : (drawerGlass.effectiveLightBackdrop ? Qt.rgba(0.06, 0.09, 0.16, 0.10) : Qt.rgba(1, 1, 1, 0.09)))
            : (ShellState.materialEnabled ? Theme.m3SurfaceHigh : (drawerGlass.effectiveLightBackdrop ? Qt.rgba(0.06, 0.09, 0.16, 0.05) : Qt.rgba(1, 1, 1, 0.04)))
        border.color: ShellState.materialEnabled ? "transparent" : (drawerGlass.effectiveLightBackdrop ? Qt.rgba(0.06, 0.09, 0.16, 0.12) : Qt.rgba(1, 1, 1, 0.08))
        border.width: ShellState.materialEnabled ? 0 : 1

        RowLayout {
            anchors.fill: parent
            anchors.leftMargin: 12
            anchors.rightMargin: 12
            spacing: 10

            ColumnLayout {
                Layout.fillWidth: true
                spacing: 1
                Text {
                    text: tRow.label
                    font.family: Theme.fontFamily
                    font.pixelSize: 12
                    font.bold: true
                    color: drawerGlass.adaptiveTextPrimary
                }
                Text {
                    visible: tRow.subtitle.length > 0
                    text: tRow.subtitle
                    font.family: Theme.fontMono
                    font.pixelSize: 9
                    color: drawerGlass.adaptiveTextMuted
                }
            }

            Rectangle {
                width: 40
                height: 22
                radius: 11
                color: tRow.checked
                    ? drawerGlass.adaptiveAccent(Theme.accentCyan)
                    : (drawerGlass.effectiveLightBackdrop ? Qt.rgba(0.06, 0.09, 0.16, 0.18) : Qt.rgba(1, 1, 1, 0.16))
                Behavior on color { ColorAnimation { duration: 150 } }

                Rectangle {
                    width: 16
                    height: 16
                    radius: 8
                    anchors.verticalCenter: parent.verticalCenter
                    x: tRow.checked ? parent.width - width - 3 : 3
                    color: "#FFFFFF"
                    Behavior on x { NumberAnimation { duration: 140; easing.type: Easing.OutCubic } }
                }
            }
        }

        MouseArea {
            id: tMouse
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: HyprlandTunerService.setValue(tRow.propKey, !tRow.checked)
        }
    }

    // ── Right-Side Floating Inspector Drawer ─────────────────────────────────
    Rectangle {
        id: drawerCard
        anchors.top: parent.top
        anchors.bottom: parent.bottom
        anchors.right: parent.right
        anchors.topMargin: 56
        anchors.bottomMargin: 14
        anchors.rightMargin: 14
        width: 382
        radius: ShellState.materialEnabled ? Theme.m3RadiusCard : 22

        color: ShellState.materialEnabled
            ? Theme.m3Surface
            : (ShellState.appleGlassEnabled
                ? "transparent"
                : (ShellState.glassEnabled ? Qt.rgba(Theme.bgModal.r, Theme.bgModal.g, Theme.bgModal.b, 0.88) : Theme.bgModal))
        border.color: (ShellState.appleGlassEnabled || ShellState.materialEnabled) ? "transparent" : Theme.borderGlow
        border.width: (ShellState.appleGlassEnabled || ShellState.materialEnabled) ? 0 : 1

        // Slide-in entrance
        transform: Translate {
            x: ShellState.hyprTunerOpen ? 0 : 40
            Behavior on x { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
        }

        LiquidGlassSurface {
            id: drawerGlass
            radius: drawerCard.radius
            visible: ShellState.glassEnabled && !ShellState.materialEnabled
            popupSurface: true
            accentColor: Theme.accentCyan
            showShadow: true
        }

        // Absorb clicks inside drawer
        MouseArea { anchors.fill: parent }

        ColumnLayout {
            anchors.fill: parent
            anchors.margins: 16
            spacing: 14

            // Header
            RowLayout {
                Layout.fillWidth: true
                spacing: 10

                Rectangle {
                    width: 34
                    height: 34
                    radius: 17
                    color: ShellState.materialEnabled
                        ? Theme.m3PrimaryContainer
                        : Qt.rgba(Theme.accentCyan.r, Theme.accentCyan.g, Theme.accentCyan.b, 0.16)
                    border.color: ShellState.materialEnabled ? "transparent" : drawerGlass.adaptiveAccent(Theme.accentCyan)
                    border.width: ShellState.materialEnabled ? 0 : 1

                    MaterialShape {
                        anchors.fill: parent
                        visible: ShellState.materialEnabled
                        shapeType: "cookie8"
                        fillColor: Theme.m3PrimaryContainer
                    }

                    Icon {
                        anchors.centerIn: parent
                        name: "sliders"
                        size: 16
                        color: ShellState.materialEnabled ? Theme.m3OnPrimaryContainer : drawerGlass.adaptiveAccent(Theme.accentCyan)
                    }
                }

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 1
                    Text {
                        text: "COMPOSITOR TUNER"
                        font.family: Theme.fontFamily
                        font.pixelSize: 13
                        font.bold: true
                        color: drawerGlass.adaptiveTextPrimary
                    }
                    Text {
                        text: HyprlandTunerService.dirty
                            ? "Live preview active • Unsaved changes"
                            : (HyprlandTunerService.savedFlash ? "Saved to antigravity-tuner.lua" : "Changes preview instantly on Hyprland")
                        font.family: Theme.fontMono
                        font.pixelSize: 9
                        color: HyprlandTunerService.savedFlash
                            ? drawerGlass.adaptiveAccent(Theme.accentEmerald)
                            : (HyprlandTunerService.dirty ? drawerGlass.adaptiveAccent(Theme.accentAmber) : drawerGlass.adaptiveTextMuted)
                    }
                }

                Rectangle {
                    width: 28
                    height: 28
                    radius: 14
                    color: xMouse.containsMouse
                        ? (drawerGlass.effectiveLightBackdrop ? Qt.rgba(0.06, 0.09, 0.16, 0.12) : Qt.rgba(1, 1, 1, 0.14))
                        : "transparent"
                    Icon { anchors.centerIn: parent; name: "x"; size: 14; color: drawerGlass.adaptiveTextMuted }
                    MouseArea {
                        id: xMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: ShellState.hyprTunerOpen = false
                    }
                }
            }

            // Live Mini Desktop Preview Card
            Rectangle {
                Layout.fillWidth: true
                height: 112
                radius: ShellState.materialEnabled ? Theme.m3RadiusInner : 16
                clip: true
                color: Qt.rgba(Theme.bgBase.r, Theme.bgBase.g, Theme.bgBase.b, 0.65)
                border.color: drawerGlass.effectiveLightBackdrop ? Qt.rgba(0.06, 0.09, 0.16, 0.14) : Qt.rgba(1, 1, 1, 0.10)
                border.width: 1

                // Ambient glow inside preview
                Rectangle {
                    width: 180; height: 180; radius: 90
                    x: -30; y: -60
                    color: Theme.accentCyan
                    opacity: HyprlandTunerService.blurEnabled ? 0.18 : 0.06
                    Behavior on opacity { NumberAnimation { duration: 200 } }
                }
                Rectangle {
                    width: 160; height: 160; radius: 80
                    x: parent.width - 110; y: 10
                    color: Theme.accentViolet
                    opacity: HyprlandTunerService.blurEnabled ? 0.16 : 0.05
                    Behavior on opacity { NumberAnimation { duration: 200 } }
                }

                Item {
                    anchors.fill: parent
                    anchors.margins: Math.max(4, HyprlandTunerService.gapsOut * 0.55)
                    Behavior on anchors.margins { NumberAnimation { duration: 110 } }

                    RowLayout {
                        anchors.fill: parent
                        spacing: Math.max(2, HyprlandTunerService.gapsIn * 0.9)

                        // Active window mock
                        Rectangle {
                            Layout.fillWidth: true
                            Layout.preferredWidth: 1.35
                            Layout.fillHeight: true
                            radius: Math.min(20, HyprlandTunerService.rounding * 0.85)
                            opacity: HyprlandTunerService.activeOpacity
                            color: Qt.rgba(Theme.bgCard.r, Theme.bgCard.g, Theme.bgCard.b, 0.90)
                            border.color: drawerGlass.adaptiveAccent(Theme.accentCyan)
                            border.width: Math.max(0, Math.min(4, HyprlandTunerService.borderSize))

                            Behavior on radius { NumberAnimation { duration: 110 } }
                            Behavior on opacity { NumberAnimation { duration: 110 } }

                            Text {
                                anchors.centerIn: parent
                                text: "ACTIVE"
                                font.family: Theme.fontMono
                                font.pixelSize: 9
                                font.bold: true
                                color: Theme.textPrimary
                            }
                        }

                        // Inactive window mock
                        Rectangle {
                            Layout.fillWidth: true
                            Layout.preferredWidth: 1.0
                            Layout.fillHeight: true
                            radius: Math.min(20, HyprlandTunerService.rounding * 0.85)
                            opacity: HyprlandTunerService.inactiveOpacity
                            color: Qt.rgba(Theme.bgSurface.r, Theme.bgSurface.g, Theme.bgSurface.b, 0.86)
                            border.color: Qt.rgba(1, 1, 1, 0.18)
                            border.width: Math.max(0, Math.min(4, HyprlandTunerService.borderSize))

                            Behavior on radius { NumberAnimation { duration: 110 } }
                            Behavior on opacity { NumberAnimation { duration: 110 } }

                            Text {
                                anchors.centerIn: parent
                                text: "INACTIVE"
                                font.family: Theme.fontMono
                                font.pixelSize: 8
                                color: Theme.textMuted
                            }
                        }
                    }
                }
            }

            // One-Click Presets Row
            RowLayout {
                Layout.fillWidth: true
                spacing: 6

                Repeater {
                    model: HyprlandTunerService.presets

                    delegate: Rectangle {
                        required property var modelData
                        readonly property bool isActive: HyprlandTunerService.activePreset === modelData.id
                        Layout.fillWidth: true
                        height: 44
                        radius: ShellState.materialEnabled ? Theme.m3RadiusInner : 12
                        color: isActive
                            ? (ShellState.materialEnabled
                                ? Theme.m3PrimaryContainer
                                : Qt.rgba(Theme.accentCyan.r, Theme.accentCyan.g, Theme.accentCyan.b, drawerGlass.effectiveLightBackdrop ? 0.24 : 0.18))
                            : (pMouse.containsMouse
                                ? (ShellState.materialEnabled ? Theme.m3SurfaceHighest : (drawerGlass.effectiveLightBackdrop ? Qt.rgba(0.06, 0.09, 0.16, 0.10) : Qt.rgba(1, 1, 1, 0.09)))
                                : (ShellState.materialEnabled ? Theme.m3SurfaceHigh : (drawerGlass.effectiveLightBackdrop ? Qt.rgba(0.06, 0.09, 0.16, 0.05) : Qt.rgba(1, 1, 1, 0.04))))
                        border.color: ShellState.materialEnabled
                            ? "transparent"
                            : (isActive ? drawerGlass.adaptiveAccent(Theme.accentCyan) : (drawerGlass.effectiveLightBackdrop ? Qt.rgba(0.06, 0.09, 0.16, 0.12) : Qt.rgba(1, 1, 1, 0.08)))
                        border.width: ShellState.materialEnabled ? 0 : 1

                        ColumnLayout {
                            anchors.centerIn: parent
                            spacing: 1
                            Text {
                                Layout.alignment: Qt.AlignHCenter
                                text: modelData.name
                                font.family: Theme.fontFamily
                                font.pixelSize: 11
                                font.bold: true
                                color: isActive
                                    ? (ShellState.materialEnabled ? Theme.m3OnPrimaryContainer : drawerGlass.adaptiveAccent(Theme.accentCyan))
                                    : drawerGlass.adaptiveTextPrimary
                            }
                            Text {
                                Layout.alignment: Qt.AlignHCenter
                                text: modelData.desc
                                font.family: Theme.fontMono
                                font.pixelSize: 7
                                color: drawerGlass.adaptiveTextMuted
                            }
                        }

                        MouseArea {
                            id: pMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: HyprlandTunerService.applyPreset(modelData.id)
                        }
                    }
                }
            }

            // Segmented Tabs (Geometry / Glass & Light / Motion)
            Rectangle {
                Layout.fillWidth: true
                height: 36
                radius: 18
                color: drawerGlass.effectiveLightBackdrop ? Qt.rgba(0.06, 0.09, 0.16, 0.08) : Qt.rgba(1, 1, 1, 0.06)

                RowLayout {
                    anchors.fill: parent
                    anchors.margins: 3
                    spacing: 3

                    Repeater {
                        model: [
                            { key: "geometry", label: "Geometry" },
                            { key: "glass",    label: "Glass & Light" },
                            { key: "motion",   label: "Motion" }
                        ]

                        delegate: Rectangle {
                            required property var modelData
                            readonly property bool active: tunerWin.activeTab === modelData.key
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            radius: 15
                            color: active
                                ? (ShellState.materialEnabled ? Theme.m3PrimaryContainer : (drawerGlass.effectiveLightBackdrop ? Qt.rgba(1, 1, 1, 0.72) : Qt.rgba(1, 1, 1, 0.16)))
                                : "transparent"

                            Text {
                                anchors.centerIn: parent
                                text: modelData.label
                                font.family: Theme.fontFamily
                                font.pixelSize: 11
                                font.bold: active
                                color: active
                                    ? (ShellState.materialEnabled ? Theme.m3OnPrimaryContainer : drawerGlass.adaptiveTextPrimary)
                                    : drawerGlass.adaptiveTextMuted
                            }

                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: tunerWin.activeTab = modelData.key
                            }
                        }
                    }
                }
            }

            // Scrollable Controls Area
            Flickable {
                Layout.fillWidth: true
                Layout.fillHeight: true
                clip: true
                contentHeight: controlsCol.implicitHeight + 8

                ColumnLayout {
                    id: controlsCol
                    width: parent.width
                    spacing: 14

                    // ── Geometry Tab ─────────────────────────────────────────
                    ColumnLayout {
                        visible: tunerWin.activeTab === "geometry"
                        Layout.fillWidth: true
                        spacing: 14

                        TunerSlider {
                            label: "Inner Gaps (between windows)"
                            propKey: "gapsIn"
                            value: HyprlandTunerService.gapsIn
                            minVal: 0; maxVal: 24; stepVal: 1; defaultVal: 4
                        }
                        TunerSlider {
                            label: "Outer Gaps (screen edges)"
                            propKey: "gapsOut"
                            value: HyprlandTunerService.gapsOut
                            minVal: 0; maxVal: 40; stepVal: 1; defaultVal: 8
                        }
                        TunerSlider {
                            label: "Corner Radius"
                            propKey: "rounding"
                            value: HyprlandTunerService.rounding
                            minVal: 0; maxVal: 28; stepVal: 1; defaultVal: 10
                        }
                        TunerSlider {
                            label: "Border Width"
                            propKey: "borderSize"
                            value: HyprlandTunerService.borderSize
                            minVal: 0; maxVal: 6; stepVal: 1; defaultVal: 2
                        }

                        Text {
                            Layout.fillWidth: true
                            Layout.topMargin: 4
                            text: "Tip: Double-click any slider to reset it to default."
                            font.family: Theme.fontMono
                            font.pixelSize: 9
                            color: drawerGlass.adaptiveTextMuted
                        }
                    }

                    // ── Glass & Light Tab ────────────────────────────────────
                    ColumnLayout {
                        visible: tunerWin.activeTab === "glass"
                        Layout.fillWidth: true
                        spacing: 12

                        TunerSlider {
                            label: "Active Window Opacity"
                            propKey: "activeOpacity"
                            value: HyprlandTunerService.activeOpacity
                            minVal: 0.60; maxVal: 1.00; stepVal: 0.02; defaultVal: 1.0
                            isFloat: true
                        }
                        TunerSlider {
                            label: "Inactive Window Opacity"
                            propKey: "inactiveOpacity"
                            value: HyprlandTunerService.inactiveOpacity
                            minVal: 0.50; maxVal: 1.00; stepVal: 0.02; defaultVal: 0.92
                            isFloat: true
                        }

                        TunerToggle {
                            label: "Background Blur"
                            subtitle: "Frosted glass behind transparent windows"
                            propKey: "blurEnabled"
                            checked: HyprlandTunerService.blurEnabled
                        }
                        TunerSlider {
                            label: "Blur Size"
                            propKey: "blurSize"
                            value: HyprlandTunerService.blurSize
                            minVal: 1; maxVal: 16; stepVal: 1; defaultVal: 6
                            dimmed: !HyprlandTunerService.blurEnabled
                        }
                        TunerSlider {
                            label: "Blur Passes"
                            propKey: "blurPasses"
                            value: HyprlandTunerService.blurPasses
                            minVal: 1; maxVal: 4; stepVal: 1; defaultVal: 2
                            suffix: "x"
                            dimmed: !HyprlandTunerService.blurEnabled
                        }

                        TunerToggle {
                            label: "Drop Shadows"
                            subtitle: "Depth glow around floating & tiled windows"
                            propKey: "shadowEnabled"
                            checked: HyprlandTunerService.shadowEnabled
                        }
                        TunerSlider {
                            label: "Shadow Range"
                            propKey: "shadowRange"
                            value: HyprlandTunerService.shadowRange
                            minVal: 0; maxVal: 60; stepVal: 2; defaultVal: 28
                            dimmed: !HyprlandTunerService.shadowEnabled
                        }
                    }

                    // ── Motion Tab ───────────────────────────────────────────
                    ColumnLayout {
                        visible: tunerWin.activeTab === "motion"
                        Layout.fillWidth: true
                        spacing: 12

                        TunerToggle {
                            label: "Compositor Animations"
                            subtitle: "Smooth workspace, window & layer transitions"
                            propKey: "animationsEnabled"
                            checked: HyprlandTunerService.animationsEnabled
                        }

                        Rectangle {
                            Layout.fillWidth: true
                            implicitHeight: noteCol.implicitHeight + 20
                            radius: 12
                            color: ShellState.materialEnabled ? Theme.m3SurfaceHigh : (drawerGlass.effectiveLightBackdrop ? Qt.rgba(0.06, 0.09, 0.16, 0.06) : Qt.rgba(1, 1, 1, 0.04))

                            ColumnLayout {
                                id: noteCol
                                anchors.left: parent.left
                                anchors.right: parent.right
                                anchors.top: parent.top
                                anchors.margins: 10
                                spacing: 4
                                Text {
                                    text: "PERSISTENCE"
                                    font.family: Theme.fontMono
                                    font.pixelSize: 9
                                    font.bold: true
                                    color: drawerGlass.adaptiveAccent(Theme.accentCyan)
                                }
                                Text {
                                    Layout.fillWidth: true
                                    text: "Clicking Save writes ~/.config/hypr/antigravity-tuner.lua, which hyprland.lua loads automatically on startup and reload."
                                    font.family: Theme.fontFamily
                                    font.pixelSize: 11
                                    color: drawerGlass.adaptiveTextSecondary
                                    wrapMode: Text.WordWrap
                                }
                            }
                        }
                    }
                }
            }

            // Bottom Action Bar
            RowLayout {
                Layout.fillWidth: true
                spacing: 8

                Rectangle {
                    Layout.fillWidth: true
                    Layout.preferredWidth: 1
                    height: 38
                    radius: 12
                    opacity: HyprlandTunerService.dirty ? 1.0 : 0.45
                    color: revMouse.containsMouse && HyprlandTunerService.dirty
                        ? (drawerGlass.effectiveLightBackdrop ? Qt.rgba(0.06, 0.09, 0.16, 0.12) : Qt.rgba(1, 1, 1, 0.14))
                        : (ShellState.materialEnabled ? Theme.m3SurfaceHigh : (drawerGlass.effectiveLightBackdrop ? Qt.rgba(0.06, 0.09, 0.16, 0.07) : Qt.rgba(1, 1, 1, 0.06)))
                    border.color: ShellState.materialEnabled ? "transparent" : (drawerGlass.effectiveLightBackdrop ? Qt.rgba(0.06, 0.09, 0.16, 0.14) : Qt.rgba(1, 1, 1, 0.10))
                    border.width: ShellState.materialEnabled ? 0 : 1

                    Text {
                        anchors.centerIn: parent
                        text: "Revert"
                        font.family: Theme.fontFamily
                        font.pixelSize: 12
                        font.bold: true
                        color: drawerGlass.adaptiveTextPrimary
                    }

                    MouseArea {
                        id: revMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        enabled: HyprlandTunerService.dirty
                        cursorShape: Qt.PointingHandCursor
                        onClicked: HyprlandTunerService.revert()
                    }
                }

                Rectangle {
                    Layout.fillWidth: true
                    Layout.preferredWidth: 1.5
                    height: 38
                    radius: 12
                    color: HyprlandTunerService.savedFlash
                        ? Theme.accentEmerald
                        : (saveMouse.containsMouse ? Qt.lighter(Theme.accentCyan, 1.12) : Theme.accentCyan)

                    RowLayout {
                        anchors.centerIn: parent
                        spacing: 6
                        Icon {
                            name: HyprlandTunerService.savedFlash ? "check" : "sliders"
                            size: 13
                            color: "#0F172A"
                        }
                        Text {
                            text: HyprlandTunerService.savedFlash ? "Saved!" : "Save & Apply"
                            font.family: Theme.fontFamily
                            font.pixelSize: 12
                            font.bold: true
                            color: "#0F172A"
                        }
                    }

                    MouseArea {
                        id: saveMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: HyprlandTunerService.save()
                    }
                }
            }
        }
    }
}
