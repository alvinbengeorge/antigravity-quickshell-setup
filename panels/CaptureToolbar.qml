import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import "../theme"
import "../services"
import "../components"

PanelWindow {
    id: capWin

    readonly property bool toolbarVisible: ShellState.captureToolbarOpen
    readonly property bool countdownVisible: CaptureService.delayRemaining > 0
    readonly property bool toastVisible: CaptureService.showToast && !toolbarVisible && !countdownVisible

    visible: toolbarVisible || countdownVisible || toastVisible

    // Local GNOME-style two-step selection state
    property string captureKind: "screenshot" // "screenshot" | "record" | "ocr"
    property string targetMode: "region"      // "region" | "screen" | "window"

    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }

    color: "transparent"
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.namespace: "quickshell:capture:toolbar"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: toolbarVisible ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None

    // Capture full screen only when toolbar is open; click-through outside toast/countdown
    mask: Region {
        Region {
            x: capWin.toolbarVisible ? 0 : (capWin.toastVisible ? Math.round(toastCard.x) : (capWin.countdownVisible ? Math.round(countdownPill.x) : 0))
            y: capWin.toolbarVisible ? 0 : (capWin.toastVisible ? Math.round(toastCard.y) : (capWin.countdownVisible ? Math.round(countdownPill.y) : 0))
            width: capWin.toolbarVisible ? Math.round(capWin.width) : (capWin.toastVisible ? Math.round(toastCard.width) : (capWin.countdownVisible ? Math.round(countdownPill.width) : 0))
            height: capWin.toolbarVisible ? Math.round(capWin.height) : (capWin.toastVisible ? Math.round(toastCard.height) : (capWin.countdownVisible ? Math.round(countdownPill.height) : 0))
        }
    }

    // Subtle dim scrim behind the GNOME-style floating panel
    Rectangle {
        anchors.fill: parent
        visible: capWin.toolbarVisible
        color: Qt.rgba(0, 0, 0, 0.24)
        MouseArea {
            anchors.fill: parent
            onClicked: ShellState.captureToolbarOpen = false
        }
    }

    Shortcut {
        sequence: "Escape"
        enabled: capWin.toolbarVisible || capWin.countdownVisible
        onActivated: {
            if (capWin.countdownVisible) CaptureService.cancelPending();
            ShellState.captureToolbarOpen = false;
        }
    }

    Shortcut {
        sequence: "Return"
        enabled: capWin.toolbarVisible
        onActivated: capWin.fireCapture()
    }

    function fireCapture() {
        if (capWin.captureKind === "record") {
            if (CaptureService.isRecording) {
                CaptureService.stopRecording();
                ShellState.captureToolbarOpen = false;
            } else {
                CaptureService.trigger(capWin.targetMode === "screen" ? "recScreen" : "recRegion");
            }
        } else if (capWin.captureKind === "ocr") {
            CaptureService.trigger("ocr");
        } else {
            CaptureService.trigger(capWin.targetMode);
        }
    }

    // ── GNOME-Inspired Floating Control Card ─────────────────────────────────
    Item {
        id: cardWrap
        visible: capWin.toolbarVisible
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: parent.bottom
        anchors.bottomMargin: 56
        width: 348
        height: mainCard.height

        Rectangle {
            id: mainCard
            width: parent.width
            height: cardCol.implicitHeight + 34
            radius: ShellState.materialEnabled ? Theme.m3RadiusCard : 28

            color: ShellState.materialEnabled
                ? Theme.m3SurfaceHigh
                : (ShellState.appleGlassEnabled
                    ? "transparent"
                    : (ShellState.glassEnabled ? Qt.rgba(0.11, 0.12, 0.14, 0.88) : Theme.bgModal))
            border.color: (ShellState.appleGlassEnabled || ShellState.materialEnabled)
                ? "transparent"
                : Qt.rgba(1, 1, 1, 0.12)
            border.width: (ShellState.appleGlassEnabled || ShellState.materialEnabled) ? 0 : 1

            LiquidGlassSurface {
                id: cardGlass
                radius: mainCard.radius
                visible: ShellState.glassEnabled && !ShellState.materialEnabled
                popupSurface: true
                accentColor: capWin.captureKind === "record" ? Theme.accentRose : Theme.accentCyan
                showShadow: true
            }

            // Absorb clicks inside the card
            MouseArea { anchors.fill: parent }

            ColumnLayout {
                id: cardCol
                z: 5
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.top: parent.top
                anchors.margins: 17
                spacing: 16

                // ── Top Row: 3 Target Tiles (Selection / Screen / Window) ────
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 8

                    Repeater {
                        model: [
                            { key: "region", label: "Selection", icon: "maximize-2", enabledInRec: true,  enabledInOcr: true },
                            { key: "screen", label: "Screen",    icon: "monitor",    enabledInRec: true,  enabledInOcr: false },
                            { key: "window", label: "Window",    icon: "layers",     enabledInRec: false, enabledInOcr: false }
                        ]

                        delegate: Rectangle {
                            required property var modelData
                            readonly property bool isAvailable: capWin.captureKind === "screenshot"
                                || (capWin.captureKind === "record" && modelData.enabledInRec)
                                || (capWin.captureKind === "ocr" && modelData.enabledInOcr)
                            readonly property bool isSelected: (capWin.captureKind === "ocr" && modelData.key === "region")
                                || (capWin.captureKind !== "ocr" && capWin.targetMode === modelData.key && isAvailable)

                            Layout.fillWidth: true
                            height: 66
                            radius: ShellState.materialEnabled ? Theme.m3RadiusInner : 16
                            opacity: isAvailable ? 1.0 : 0.34

                            color: isSelected
                                ? (ShellState.materialEnabled
                                    ? Theme.m3PrimaryContainer
                                    : (cardGlass.effectiveLightBackdrop ? Qt.rgba(0.06, 0.09, 0.16, 0.16) : Qt.rgba(1, 1, 1, 0.16)))
                                : (tileMouse.containsMouse && isAvailable
                                    ? (cardGlass.effectiveLightBackdrop ? Qt.rgba(0.06, 0.09, 0.16, 0.09) : Qt.rgba(1, 1, 1, 0.08))
                                    : "transparent")
                            border.color: (ShellState.materialEnabled || !isSelected)
                                ? "transparent"
                                : (cardGlass.effectiveLightBackdrop ? Qt.rgba(0.06, 0.09, 0.16, 0.16) : Qt.rgba(1, 1, 1, 0.18))
                            border.width: (ShellState.materialEnabled || !isSelected) ? 0 : 1

                            ColumnLayout {
                                anchors.centerIn: parent
                                spacing: 7

                                Icon {
                                    Layout.alignment: Qt.AlignHCenter
                                    name: modelData.icon
                                    size: 22
                                    color: isSelected
                                        ? (ShellState.materialEnabled ? Theme.m3OnPrimaryContainer : cardGlass.adaptiveTextPrimary)
                                        : cardGlass.adaptiveTextSecondary
                                }

                                Text {
                                    Layout.alignment: Qt.AlignHCenter
                                    text: modelData.label
                                    font.family: Theme.fontFamily
                                    font.pixelSize: 11
                                    font.bold: isSelected
                                    color: isSelected
                                        ? (ShellState.materialEnabled ? Theme.m3OnPrimaryContainer : cardGlass.adaptiveTextPrimary)
                                        : cardGlass.adaptiveTextSecondary
                                }
                            }

                            MouseArea {
                                id: tileMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                enabled: isAvailable
                                cursorShape: Qt.PointingHandCursor
                                onClicked: capWin.targetMode = modelData.key
                            }
                        }
                    }
                }

                // ── Bottom Row: Segmented Toggle · Big Shutter · Option Pill ─
                Item {
                    Layout.fillWidth: true
                    height: 60

                    // Left: Compact segmented mode switcher (Photo / Record / OCR)
                    Rectangle {
                        anchors.left: parent.left
                        anchors.verticalCenter: parent.verticalCenter
                        height: 36
                        width: segRow.implicitWidth + 6
                        radius: 18
                        color: cardGlass.effectiveLightBackdrop ? Qt.rgba(0.06, 0.09, 0.16, 0.10) : Qt.rgba(1, 1, 1, 0.09)

                        RowLayout {
                            id: segRow
                            anchors.centerIn: parent
                            spacing: 2

                            Repeater {
                                model: [
                                    { key: "screenshot", icon: "image" },
                                    { key: "record",     icon: "disc" },
                                    { key: "ocr",        icon: "type" }
                                ]

                                delegate: Rectangle {
                                    required property var modelData
                                    readonly property bool active: capWin.captureKind === modelData.key
                                    width: 32
                                    height: 30
                                    radius: 15
                                    color: active
                                        ? (modelData.key === "record"
                                            ? Qt.rgba(Theme.accentRose.r, Theme.accentRose.g, Theme.accentRose.b, 0.28)
                                            : (ShellState.materialEnabled ? Theme.m3PrimaryContainer : (cardGlass.effectiveLightBackdrop ? Qt.rgba(1, 1, 1, 0.72) : Qt.rgba(1, 1, 1, 0.20))))
                                        : (segMouse.containsMouse ? Qt.rgba(1, 1, 1, 0.08) : "transparent")

                                    Icon {
                                        anchors.centerIn: parent
                                        name: modelData.icon
                                        size: 14
                                        color: active
                                            ? (modelData.key === "record"
                                                ? cardGlass.adaptiveAccent(Theme.accentRose)
                                                : (ShellState.materialEnabled ? Theme.m3OnPrimaryContainer : cardGlass.adaptiveTextPrimary))
                                            : cardGlass.adaptiveTextMuted
                                    }

                                    MouseArea {
                                        id: segMouse
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: {
                                            capWin.captureKind = modelData.key;
                                            if (modelData.key === "record" && capWin.targetMode === "window") {
                                                capWin.targetMode = "region";
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }

                    // Center: Iconic GNOME Circular Shutter / Record Button
                    Item {
                        id: shutterHit
                        z: 10
                        anchors.centerIn: parent
                        width: 66
                        height: 66

                        Rectangle {
                            id: shutterOuter
                            anchors.centerIn: parent
                            width: 58
                            height: 58
                            radius: 29
                            color: "transparent"
                            border.color: cardGlass.effectiveLightBackdrop ? Qt.rgba(0.06, 0.09, 0.16, 0.75) : Qt.rgba(1, 1, 1, 0.92)
                            border.width: 3
                            scale: shutterMouse.pressed ? 0.91 : (shutterMouse.containsMouse ? 1.05 : 1.0)
                            Behavior on scale { NumberAnimation { duration: 110; easing.type: Easing.OutCubic } }

                            Rectangle {
                                anchors.centerIn: parent
                                width: CaptureService.isRecording && capWin.captureKind === "record" ? 20 : 46
                                height: CaptureService.isRecording && capWin.captureKind === "record" ? 20 : 46
                                radius: CaptureService.isRecording && capWin.captureKind === "record" ? 5 : 23
                                color: capWin.captureKind === "record"
                                    ? "#EF4444"
                                    : (capWin.captureKind === "ocr"
                                        ? Theme.accentViolet
                                        : (cardGlass.effectiveLightBackdrop ? "#0F172A" : "#FFFFFF"))
                                Behavior on width { NumberAnimation { duration: 130 } }
                                Behavior on height { NumberAnimation { duration: 130 } }
                                Behavior on radius { NumberAnimation { duration: 130 } }
                            }
                        }

                        MouseArea {
                            id: shutterMouse
                            z: 10
                            anchors.fill: parent
                            hoverEnabled: true
                            acceptedButtons: Qt.LeftButton
                            cursorShape: Qt.PointingHandCursor
                            onClicked: capWin.fireCapture()
                        }
                    }

                    // Right: Context-aware compact option pills
                    RowLayout {
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 6

                        // Delay toggle (always useful)
                        Rectangle {
                            width: 34
                            height: 34
                            radius: 17
                            color: CaptureService.delaySeconds > 0
                                ? Qt.rgba(Theme.accentAmber.r, Theme.accentAmber.g, Theme.accentAmber.b, cardGlass.effectiveLightBackdrop ? 0.28 : 0.22)
                                : (dlyMouse.containsMouse
                                    ? (cardGlass.effectiveLightBackdrop ? Qt.rgba(0.06, 0.09, 0.16, 0.16) : Qt.rgba(1, 1, 1, 0.14))
                                    : (cardGlass.effectiveLightBackdrop ? Qt.rgba(0.06, 0.09, 0.16, 0.10) : Qt.rgba(1, 1, 1, 0.09)))

                            Text {
                                anchors.centerIn: parent
                                text: CaptureService.delaySeconds + "s"
                                font.family: Theme.fontMono
                                font.pixelSize: 10
                                font.bold: true
                                color: CaptureService.delaySeconds > 0
                                    ? cardGlass.adaptiveAccent(Theme.accentAmber)
                                    : cardGlass.adaptiveTextSecondary
                            }

                            MouseArea {
                                id: dlyMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: CaptureService.cycleDelay()
                            }
                        }

                        // Rightmost pill: Audio (in Record mode) OR Output mode (in Screenshot mode)
                        Rectangle {
                            visible: capWin.captureKind === "record"
                            width: 34
                            height: 34
                            radius: 17
                            color: CaptureService.audioMode !== "off"
                                ? Qt.rgba(Theme.accentEmerald.r, Theme.accentEmerald.g, Theme.accentEmerald.b, cardGlass.effectiveLightBackdrop ? 0.28 : 0.22)
                                : (audMouse.containsMouse
                                    ? (cardGlass.effectiveLightBackdrop ? Qt.rgba(0.06, 0.09, 0.16, 0.16) : Qt.rgba(1, 1, 1, 0.14))
                                    : (cardGlass.effectiveLightBackdrop ? Qt.rgba(0.06, 0.09, 0.16, 0.10) : Qt.rgba(1, 1, 1, 0.09)))

                            Text {
                                anchors.centerIn: parent
                                text: CaptureService.audioMode === "off" ? "M" : (CaptureService.audioMode === "system" ? "S" : "MIC")
                                font.family: Theme.fontMono
                                font.pixelSize: CaptureService.audioMode === "mic" ? 8 : 10
                                font.bold: true
                                color: CaptureService.audioMode !== "off"
                                    ? cardGlass.adaptiveAccent(Theme.accentEmerald)
                                    : cardGlass.adaptiveTextMuted
                            }

                            MouseArea {
                                id: audMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: CaptureService.cycleAudioMode()
                            }
                        }

                        Rectangle {
                            visible: capWin.captureKind === "screenshot"
                            width: 34
                            height: 34
                            radius: 17
                            color: outMouse.containsMouse
                                ? (cardGlass.effectiveLightBackdrop ? Qt.rgba(0.06, 0.09, 0.16, 0.16) : Qt.rgba(1, 1, 1, 0.14))
                                : (cardGlass.effectiveLightBackdrop ? Qt.rgba(0.06, 0.09, 0.16, 0.10) : Qt.rgba(1, 1, 1, 0.09))

                            Icon {
                                anchors.centerIn: parent
                                name: CaptureService.outputMode === "clip" ? "copy" : (CaptureService.outputMode === "save" ? "folder" : "check")
                                size: 13
                                color: cardGlass.adaptiveTextSecondary
                            }

                            MouseArea {
                                id: outMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: CaptureService.cycleOutputMode()
                            }
                        }
                    }
                }
            }
        }

        // Subtle GNOME-style floating close button on top-right corner
        Rectangle {
            anchors.right: mainCard.right
            anchors.top: mainCard.top
            anchors.rightMargin: -10
            anchors.topMargin: -10
            width: 28
            height: 28
            radius: 14
            color: closeMouse.containsMouse ? "#3F3F46" : "#27272A"
            border.color: Qt.rgba(1, 1, 1, 0.18)
            border.width: 1

            Icon {
                anchors.centerIn: parent
                name: "x"
                size: 12
                color: "#FFFFFF"
            }

            MouseArea {
                id: closeMouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: ShellState.captureToolbarOpen = false
            }
        }

        // Tiny subtle caption below the card showing current option labels
        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.top: mainCard.bottom
            anchors.topMargin: 10
            text: capWin.captureKind === "record"
                ? ("Record " + (capWin.targetMode === "screen" ? "Screen" : "Selection") + "  •  Audio: " + (CaptureService.audioMode === "off" ? "Muted" : (CaptureService.audioMode === "system" ? "System" : "Mic")) + (CaptureService.delaySeconds > 0 ? "  •  " + CaptureService.delaySeconds + "s delay" : ""))
                : (capWin.captureKind === "ocr"
                    ? ("OCR Text to Clipboard" + (CaptureService.delaySeconds > 0 ? "  •  " + CaptureService.delaySeconds + "s delay" : ""))
                    : ((CaptureService.outputMode === "both" ? "Save & Copy" : (CaptureService.outputMode === "clip" ? "Clipboard Only" : "Save to Disk")) + (CaptureService.delaySeconds > 0 ? "  •  " + CaptureService.delaySeconds + "s delay" : "") + "  •  Enter to capture"))
            font.family: Theme.fontMono
            font.pixelSize: 10
            color: Qt.rgba(1, 1, 1, 0.78)
        }
    }

    // ── Delay Countdown Pill ─────────────────────────────────────────────────
    Rectangle {
        id: countdownPill
        visible: capWin.countdownVisible
        anchors.centerIn: parent
        width: 96
        height: 96
        radius: 48
        color: Qt.rgba(0.11, 0.12, 0.14, 0.88)
        border.color: Theme.accentAmber
        border.width: 2

        Text {
            anchors.centerIn: parent
            text: String(CaptureService.delayRemaining)
            font.family: Theme.fontMono
            font.pixelSize: 40
            font.bold: true
            color: Theme.accentAmber
        }

        MouseArea {
            anchors.fill: parent
            cursorShape: Qt.PointingHandCursor
            onClicked: CaptureService.cancelPending()
        }
    }

    // ── Post-Capture Mini Preview Toast ──────────────────────────────────────
    Rectangle {
        id: toastCard
        visible: capWin.toastVisible
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        anchors.rightMargin: 24
        anchors.bottomMargin: 24
        width: 286
        height: toastCol.implicitHeight + 20
        radius: ShellState.materialEnabled ? Theme.m3RadiusCard : 18

        color: ShellState.materialEnabled
            ? Theme.m3SurfaceHigh
            : (ShellState.appleGlassEnabled
                ? "transparent"
                : (ShellState.glassEnabled ? Qt.rgba(0.11, 0.12, 0.14, 0.90) : Theme.bgModal))
        border.color: (ShellState.appleGlassEnabled || ShellState.materialEnabled) ? "transparent" : Qt.rgba(1, 1, 1, 0.12)
        border.width: (ShellState.appleGlassEnabled || ShellState.materialEnabled) ? 0 : 1

        LiquidGlassSurface {
            id: toastGlass
            radius: toastCard.radius
            visible: ShellState.glassEnabled && !ShellState.materialEnabled && capWin.toastVisible
            popupSurface: true
            accentColor: CaptureService.lastCaptureType === "video" ? Theme.accentRose : Theme.accentCyan
            showShadow: true
        }

        ColumnLayout {
            id: toastCol
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.margins: 10
            spacing: 8

            Rectangle {
                visible: CaptureService.lastCaptureType === "image" && CaptureService.lastCapturePath.length > 0
                Layout.fillWidth: true
                height: 118
                radius: 12
                clip: true
                color: Qt.rgba(0, 0, 0, 0.30)

                Image {
                    anchors.fill: parent
                    source: CaptureService.lastCapturePath ? ("file://" + CaptureService.lastCapturePath) : ""
                    fillMode: Image.PreserveAspectCrop
                    cache: false
                    asynchronous: true
                }
            }

            RowLayout {
                Layout.fillWidth: true
                spacing: 6

                Icon {
                    name: CaptureService.lastCaptureType === "video" ? "disc" : (CaptureService.lastCaptureType === "ocr" ? "type" : "image")
                    size: 13
                    color: toastGlass.adaptiveAccent(CaptureService.lastCaptureType === "video" ? Theme.accentRose : Theme.accentCyan)
                }

                Text {
                    Layout.fillWidth: true
                    text: CaptureService.lastCaptureType === "ocr"
                        ? "OCR Text Copied"
                        : (CaptureService.lastCaptureName || "Captured")
                    font.family: Theme.fontMono
                    font.pixelSize: 10
                    font.bold: true
                    color: toastGlass.adaptiveTextPrimary
                    elide: Text.ElideMiddle
                }

                MouseArea {
                    width: 18
                    height: 18
                    cursorShape: Qt.PointingHandCursor
                    onClicked: CaptureService.showToast = false
                    Icon {
                        anchors.centerIn: parent
                        name: "x"
                        size: 11
                        color: toastGlass.adaptiveTextMuted
                    }
                }
            }

            Text {
                visible: CaptureService.lastCaptureType === "ocr" && CaptureService.lastOcrPreview.length > 0
                Layout.fillWidth: true
                text: CaptureService.lastOcrPreview
                font.family: Theme.fontFamily
                font.pixelSize: 10
                color: toastGlass.adaptiveTextSecondary
                wrapMode: Text.WordWrap
                maximumLineCount: 3
                elide: Text.ElideRight
            }

            RowLayout {
                visible: CaptureService.lastCaptureType !== "ocr"
                Layout.fillWidth: true
                spacing: 6

                Repeater {
                    model: CaptureService.lastCaptureType === "image"
                        ? [
                            { id: "copy", label: "Copy", icon: "copy" },
                            { id: "edit", label: "Edit", icon: "type" },
                            { id: "open", label: "Open", icon: "maximize-2" },
                            { id: "dir",  label: "Dir",  icon: "folder" }
                        ]
                        : [
                            { id: "copy", label: "Copy",   icon: "copy" },
                            { id: "open", label: "Open",   icon: "maximize-2" },
                            { id: "dir",  label: "Folder", icon: "folder" }
                        ]

                    delegate: Rectangle {
                        required property var modelData
                        Layout.fillWidth: true
                        height: 28
                        radius: 10
                        color: taMouse.containsMouse
                            ? (toastGlass.effectiveLightBackdrop ? Qt.rgba(1, 1, 1, 0.56) : Qt.rgba(1, 1, 1, 0.14))
                            : (ShellState.materialEnabled ? Theme.m3SurfaceHighest : (toastGlass.effectiveLightBackdrop ? Qt.rgba(1, 1, 1, 0.30) : Qt.rgba(1, 1, 1, 0.06)))
                        border.color: ShellState.materialEnabled ? "transparent" : (toastGlass.effectiveLightBackdrop ? Qt.rgba(0.06, 0.09, 0.16, 0.14) : Qt.rgba(1, 1, 1, 0.10))
                        border.width: ShellState.materialEnabled ? 0 : 1

                        RowLayout {
                            anchors.centerIn: parent
                            spacing: 4
                            Icon { name: modelData.icon; size: 11; color: toastGlass.adaptiveTextPrimary }
                            Text {
                                text: modelData.label
                                font.family: Theme.fontMono
                                font.pixelSize: 9
                                font.bold: true
                                color: toastGlass.adaptiveTextPrimary
                            }
                        }

                        MouseArea {
                            id: taMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                if (modelData.id === "copy") CaptureService.copyLastCapture();
                                else if (modelData.id === "edit") CaptureService.editLastCapture();
                                else if (modelData.id === "open") CaptureService.openLastCapture();
                                else if (modelData.id === "dir") CaptureService.openLastFolder();
                            }
                        }
                    }
                }
            }
        }
    }
}
