import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import Quickshell
import Quickshell.Wayland
import "../theme"
import "../services"
import "../components"

Item {
    id: rootWrapper

    // ── Physical Monitor Identify Overlay (shown on every screen for 2.6s) ──
    Variants {
        model: Quickshell.screens

        PanelWindow {
            required property ShellScreen modelData
            screen: modelData
            visible: DisplayService.identifyActive
            color: "transparent"
            exclusionMode: ExclusionMode.Ignore
            WlrLayershell.namespace: "quickshell:displayidentify"
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

            anchors {
                bottom: true
                left: true
            }
            margins {
                bottom: 42
                left: 42
            }
            implicitWidth: identifyCard.implicitWidth
            implicitHeight: identifyCard.implicitHeight

            Rectangle {
                id: identifyCard
                implicitWidth: identifyRow.implicitWidth + 36
                implicitHeight: 74
                radius: 20
                color: Qt.rgba(Theme.bgBase.r, Theme.bgBase.g, Theme.bgBase.b, 0.78)
                border.color: Theme.accentSky
                border.width: 1.5

                LiquidGlassSurface {
                    radius: 20
                    visible: ShellState.glassEnabled
                    accentColor: Theme.accentSky
                    showShadow: true
                }

                RowLayout {
                    id: identifyRow
                    anchors.centerIn: parent
                    spacing: 14

                    Rectangle {
                        width: 42
                        height: 42
                        radius: 12
                        color: Qt.rgba(Theme.accentSky.r, Theme.accentSky.g, Theme.accentSky.b, 0.18)
                        border.color: Qt.rgba(Theme.accentSky.r, Theme.accentSky.g, Theme.accentSky.b, 0.4)
                        border.width: 1

                        Text {
                            anchors.centerIn: parent
                            text: "󰍹"
                            font.family: Theme.fontMono
                            font.pixelSize: 20
                            color: Theme.accentSky
                        }
                    }

                    ColumnLayout {
                        spacing: 2
                        Text {
                            text: modelData.name
                            font.family: Theme.fontFamily
                            font.pixelSize: 20
                            font.bold: true
                            color: Theme.textPrimary
                        }
                        Text {
                            text: `${modelData.width}×${modelData.height} • Scale ${modelData.devicePixelRatio}x`
                            font.family: Theme.fontMono
                            font.pixelSize: 12
                            color: Theme.textSecondary
                        }
                    }
                }
            }
        }
    }

    // ── Main Display Settings Dialog ────────────────────────────────────────
    PanelWindow {
        id: dialog
        visible: ShellState.displaySettingsOpen
        color: "transparent"

        anchors {
            top: true
            bottom: true
            left: true
            right: true
        }

        exclusionMode: ExclusionMode.Ignore
        WlrLayershell.namespace: "quickshell:displaysettings"
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.keyboardFocus: ShellState.displaySettingsOpen ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

        property var draftMonitors: []
        property int selectedIndex: 0
        property bool hasPendingChanges: false

        // Canvas viewport mapping
        readonly property real canvasScale: 0.115
        property real originOffsetX: 160
        property real originOffsetY: 44

        function loadFromService() {
            const src = DisplayService.monitors || [];
            const copy = [];
            for (let i = 0; i < src.length; i++) {
                const m = src[i];
                copy.push({
                    id: m.id,
                    name: m.name,
                    description: m.description,
                    make: m.make,
                    model: m.model,
                    width: m.width,
                    height: m.height,
                    refreshRate: m.refreshRate,
                    mode: m.mode,
                    x: m.x,
                    y: m.y,
                    scale: m.scale,
                    transform: m.transform,
                    disabled: m.disabled,
                    focused: m.focused,
                    mirrorOf: m.mirrorOf,
                    availableModes: m.availableModes ? m.availableModes.slice() : [],
                    activeWorkspace: m.activeWorkspace
                });
            }
            draftMonitors = copy;
            if (selectedIndex >= draftMonitors.length) selectedIndex = 0;
            hasPendingChanges = false;
            recenterCanvas();
        }

        function recenterCanvas() {
            if (!draftMonitors || draftMonitors.length === 0) return;
            let minX = 999999, minY = 999999, maxX = -999999, maxY = -999999;
            for (let i = 0; i < draftMonitors.length; i++) {
                const m = draftMonitors[i];
                const effW = (m.transform === 1 || m.transform === 3) ? m.height : m.width;
                const effH = (m.transform === 1 || m.transform === 3) ? m.width : m.height;
                const w = effW / (m.scale || 1);
                const h = effH / (m.scale || 1);
                minX = Math.min(minX, m.x);
                minY = Math.min(minY, m.y);
                maxX = Math.max(maxX, m.x + w);
                maxY = Math.max(maxY, m.y + h);
            }
            const totalW = (maxX - minX) * canvasScale;
            const totalH = (maxY - minY) * canvasScale;
            originOffsetX = Math.max(24, (arrangementCanvas.width - totalW) / 2 - minX * canvasScale);
            originOffsetY = Math.max(20, (arrangementCanvas.height - totalH) / 2 - minY * canvasScale);
        }

        function normalizePositions() {
            if (!draftMonitors || draftMonitors.length === 0) return;
            let minX = 999999, minY = 999999;
            for (let i = 0; i < draftMonitors.length; i++) {
                if (draftMonitors[i].disabled) continue;
                minX = Math.min(minX, draftMonitors[i].x);
                minY = Math.min(minY, draftMonitors[i].y);
            }
            if (minX === 999999) { minX = 0; minY = 0; }
            for (let i = 0; i < draftMonitors.length; i++) {
                if (draftMonitors[i].disabled) continue;
                draftMonitors[i].x = Math.round(draftMonitors[i].x - minX);
                draftMonitors[i].y = Math.round(draftMonitors[i].y - minY);
            }
            draftMonitors = draftMonitors.slice();
            recenterCanvas();
        }

        function updateMonitorField(idx, field, value) {
            if (idx < 0 || idx >= draftMonitors.length) return;
            const updated = draftMonitors.slice();
            const item = Object.assign({}, updated[idx]);
            item[field] = value;

            if (field === "mode" && typeof value === "string") {
                const parts = value.split("@");
                if (parts.length === 2) {
                    const wh = parts[0].split("x");
                    if (wh.length === 2) {
                        item.width = parseInt(wh[0], 10) || item.width;
                        item.height = parseInt(wh[1], 10) || item.height;
                    }
                    item.refreshRate = parseFloat(parts[1]) || item.refreshRate;
                }
            }
            updated[idx] = item;
            draftMonitors = updated;
            hasPendingChanges = true;
            recenterCanvas();
        }

        function applyPreset(preset) {
            if (!draftMonitors || draftMonitors.length === 0) return;
            const list = draftMonitors.slice().map(m => Object.assign({}, m));

            let extIdx = -1;
            let intIdx = -1;
            for (let i = 0; i < list.length; i++) {
                if (list[i].name.indexOf("eDP") === 0) intIdx = i;
                else if (extIdx === -1) extIdx = i;
            }
            if (intIdx === -1) intIdx = 0;
            if (extIdx === -1 && list.length > 1) extIdx = (intIdx === 0 ? 1 : 0);

            if (preset === "hdmiLeft" && extIdx !== -1) {
                list[extIdx].disabled = false;
                list[intIdx].disabled = false;
                list[extIdx].mirrorOf = "none";
                list[intIdx].mirrorOf = "none";
                list[extIdx].x = 0;
                list[extIdx].y = 0;
                list[intIdx].x = Math.round(list[extIdx].width / (list[extIdx].scale || 1));
                list[intIdx].y = 0;
            } else if (preset === "hdmiRight" && extIdx !== -1) {
                list[extIdx].disabled = false;
                list[intIdx].disabled = false;
                list[extIdx].mirrorOf = "none";
                list[intIdx].mirrorOf = "none";
                list[intIdx].x = 0;
                list[intIdx].y = 0;
                list[extIdx].x = Math.round(list[intIdx].width / (list[intIdx].scale || 1));
                list[extIdx].y = 0;
            } else if (preset === "hdmiAbove" && extIdx !== -1) {
                list[extIdx].disabled = false;
                list[intIdx].disabled = false;
                list[extIdx].mirrorOf = "none";
                list[intIdx].mirrorOf = "none";
                list[extIdx].x = 0;
                list[extIdx].y = 0;
                list[intIdx].x = 0;
                list[intIdx].y = Math.round(list[extIdx].height / (list[extIdx].scale || 1));
            } else if (preset === "mirror" && extIdx !== -1) {
                list[extIdx].disabled = false;
                list[intIdx].disabled = false;
                list[extIdx].x = 0;
                list[extIdx].y = 0;
                list[intIdx].x = 0;
                list[intIdx].y = 0;
                list[intIdx].mirrorOf = list[extIdx].name;
                list[extIdx].mirrorOf = "none";
            } else if (preset === "laptopOnly") {
                for (let i = 0; i < list.length; i++) {
                    list[i].disabled = (i !== intIdx);
                    list[i].mirrorOf = "none";
                    if (i === intIdx) { list[i].x = 0; list[i].y = 0; }
                }
                selectedIndex = intIdx;
            } else if (preset === "externalOnly" && extIdx !== -1) {
                for (let i = 0; i < list.length; i++) {
                    list[i].disabled = (i !== extIdx);
                    list[i].mirrorOf = "none";
                    if (i === extIdx) { list[i].x = 0; list[i].y = 0; }
                }
                selectedIndex = extIdx;
            }

            draftMonitors = list;
            hasPendingChanges = true;
            recenterCanvas();
        }

        onVisibleChanged: {
            if (visible) {
                DisplayService.refresh();
                loadFromService();
            }
        }

        Connections {
            target: DisplayService
            function onMonitorsChanged() {
                if (dialog.visible && !dialog.hasPendingChanges) {
                    dialog.loadFromService();
                }
            }
        }

        // Backdrop click
        MouseArea {
            anchors.fill: parent
            onClicked: ShellState.displaySettingsOpen = false
            Rectangle {
                anchors.fill: parent
                color: "#000000"
                opacity: 0.62
            }
        }

        // Main Liquid Glass Modal Card
        Rectangle {
            id: card
            width: 880
            height: 640
            anchors.centerIn: parent
            radius: Theme.cardRadius
            color: ShellState.glassEnabled ? Qt.rgba(Theme.bgBase.r, Theme.bgBase.g, Theme.bgBase.b, 0.58) : Theme.bgModal
            border.color: ShellState.glassEnabled ? Qt.rgba(1, 1, 1, 0.14) : Theme.borderGlow
            border.width: 1
            clip: true

            LiquidGlassSurface {
                radius: Theme.cardRadius
                visible: ShellState.glassEnabled
                accentColor: Theme.accentSky
                showShadow: true
            }

            Keys.onEscapePressed: ShellState.displaySettingsOpen = false

            ColumnLayout {
                anchors.fill: parent
                anchors.margins: 22
                spacing: 14

                // ── Top Header ──────────────────────────────────────────────
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 12

                    Rectangle {
                        width: 38
                        height: 38
                        radius: 11
                        color: Qt.rgba(Theme.accentSky.r, Theme.accentSky.g, Theme.accentSky.b, 0.16)
                        border.color: Qt.rgba(Theme.accentSky.r, Theme.accentSky.g, Theme.accentSky.b, 0.35)
                        border.width: 1
                        Text {
                            anchors.centerIn: parent
                            text: "󰍺"
                            font.family: Theme.fontMono
                            font.pixelSize: 18
                            color: Theme.accentSky
                        }
                    }

                    ColumnLayout {
                        spacing: 1
                        Text {
                            text: "Display & Monitor Studio"
                            font.family: Theme.fontFamily
                            font.pixelSize: 18
                            font.bold: true
                            color: Theme.textPrimary
                        }
                        Text {
                            text: `${dialog.draftMonitors.length} display${dialog.draftMonitors.length === 1 ? "" : "s"} detected • Drag to arrange or pick a preset`
                            font.family: Theme.fontFamily
                            font.pixelSize: 11
                            color: Theme.textSecondary
                        }
                    }

                    Item { Layout.fillWidth: true }

                    // Identify button
                    Rectangle {
                        height: 32
                        radius: 16
                        implicitWidth: identifyBtnRow.implicitWidth + 20
                        color: identifyHover.containsMouse ? Qt.rgba(Theme.accentSky.r, Theme.accentSky.g, Theme.accentSky.b, 0.24) : Qt.rgba(255, 255, 255, 0.08)
                        border.color: Qt.rgba(Theme.accentSky.r, Theme.accentSky.g, Theme.accentSky.b, 0.45)
                        border.width: 1
                        RowLayout {
                            id: identifyBtnRow
                            anchors.centerIn: parent
                            spacing: 6
                            Text { text: "󰍹"; font.family: Theme.fontMono; font.pixelSize: 13; color: Theme.accentSky }
                            Text { text: "Identify"; font.family: Theme.fontFamily; font.pixelSize: 12; font.bold: true; color: Theme.textPrimary }
                        }
                        MouseArea {
                            id: identifyHover
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: DisplayService.identify()
                        }
                    }

                    // Refresh button
                    Rectangle {
                        width: 32
                        height: 32
                        radius: 16
                        color: refreshHover.containsMouse ? Qt.rgba(255, 255, 255, 0.14) : Qt.rgba(255, 255, 255, 0.07)
                        border.color: Theme.borderDim
                        border.width: 1
                        Text {
                            anchors.centerIn: parent
                            text: "󰑐"
                            font.family: Theme.fontMono
                            font.pixelSize: 14
                            color: Theme.textPrimary
                        }
                        MouseArea {
                            id: refreshHover
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                dialog.hasPendingChanges = false;
                                DisplayService.refresh();
                            }
                        }
                    }

                    // Close button
                    Rectangle {
                        width: 32
                        height: 32
                        radius: 16
                        color: closeHover.containsMouse ? Qt.rgba(1, 0.35, 0.35, 0.25) : Qt.rgba(255, 255, 255, 0.07)
                        border.color: Theme.borderDim
                        border.width: 1
                        Text {
                            anchors.centerIn: parent
                            text: "✕"
                            font.pixelSize: 13
                            color: Theme.textPrimary
                        }
                        MouseArea {
                            id: closeHover
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: ShellState.displaySettingsOpen = false
                        }
                    }
                }

                // ── Quick Presets Bar ───────────────────────────────────────
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 8

                    Text {
                        text: "QUICK LAYOUT"
                        font.family: Theme.fontMono
                        font.pixelSize: 10
                        font.bold: true
                        color: Theme.textMuted
                        Layout.rightMargin: 4
                    }

                    Repeater {
                        model: [
                            { id: "hdmiLeft",     label: "◧ HDMI Left" },
                            { id: "hdmiRight",    label: "◨ HDMI Right" },
                            { id: "hdmiAbove",    label: "⬒ HDMI Above" },
                            { id: "mirror",       label: "⧉ Mirror" },
                            { id: "laptopOnly",   label: "󰌢 Laptop Only" },
                            { id: "externalOnly", label: "󰍹 External Only" }
                        ]
                        delegate: Rectangle {
                            height: 28
                            radius: 14
                            implicitWidth: presetTxt.implicitWidth + 20
                            color: presetArea.containsMouse ? Qt.rgba(Theme.accentSky.r, Theme.accentSky.g, Theme.accentSky.b, 0.22) : Qt.rgba(255, 255, 255, 0.06)
                            border.color: presetArea.containsMouse ? Theme.accentSky : Theme.borderDim
                            border.width: 1

                            Text {
                                id: presetTxt
                                anchors.centerIn: parent
                                text: modelData.label
                                font.family: Theme.fontFamily
                                font.pixelSize: 11
                                font.bold: true
                                color: Theme.textPrimary
                            }
                            MouseArea {
                                id: presetArea
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: dialog.applyPreset(modelData.id)
                            }
                        }
                    }

                    Item { Layout.fillWidth: true }
                }

                // ── Interactive Spatial Arrangement Canvas ──────────────────
                Rectangle {
                    id: arrangementCanvas
                    Layout.fillWidth: true
                    Layout.preferredHeight: 205
                    radius: 16
                    color: Qt.rgba(0, 0, 0, 0.34)
                    border.color: Theme.borderDim
                    border.width: 1
                    clip: true

                    // Subtle coordinate grid lines
                    Canvas {
                        anchors.fill: parent
                        opacity: 0.16
                        onPaint: {
                            const ctx = getContext("2d");
                            ctx.clearRect(0, 0, width, height);
                            ctx.strokeStyle = "#ffffff";
                            ctx.lineWidth = 1;
                            const step = 28;
                            for (let gx = 0; gx < width; gx += step) {
                                ctx.beginPath();
                                ctx.moveTo(gx, 0);
                                ctx.lineTo(gx, height);
                                ctx.stroke();
                            }
                            for (let gy = 0; gy < height; gy += step) {
                                ctx.beginPath();
                                ctx.moveTo(0, gy);
                                ctx.lineTo(width, gy);
                                ctx.stroke();
                            }
                        }
                    }

                    Repeater {
                        model: dialog.draftMonitors
                        delegate: Rectangle {
                            id: monTile
                            required property var modelData
                            required property int index

                            readonly property real effW: (modelData.transform === 1 || modelData.transform === 3) ? modelData.height : modelData.width
                            readonly property real effH: (modelData.transform === 1 || modelData.transform === 3) ? modelData.width : modelData.height
                            readonly property real logicalW: effW / (modelData.scale || 1)
                            readonly property real logicalH: effH / (modelData.scale || 1)
                            readonly property bool isSelected: dialog.selectedIndex === index

                            x: modelData.disabled ? (20 + index * 190) : (dialog.originOffsetX + modelData.x * dialog.canvasScale)
                            y: modelData.disabled ? 20 : (dialog.originOffsetY + modelData.y * dialog.canvasScale)
                            width: Math.max(120, logicalW * dialog.canvasScale)
                            height: Math.max(76, logicalH * dialog.canvasScale)
                            radius: 12
                            opacity: modelData.disabled ? 0.45 : 1.0

                            color: isSelected
                                ? Qt.rgba(Theme.accentSky.r, Theme.accentSky.g, Theme.accentSky.b, 0.25)
                                : Qt.rgba(255, 255, 255, 0.08)
                            border.color: isSelected ? Theme.accentSky : Qt.rgba(255, 255, 255, 0.22)
                            border.width: isSelected ? 2 : 1

                            ColumnLayout {
                                anchors.centerIn: parent
                                spacing: 3
                                width: parent.width - 16

                                RowLayout {
                                    Layout.alignment: Qt.AlignHCenter
                                    spacing: 6
                                    Text {
                                        text: modelData.name
                                        font.family: Theme.fontFamily
                                        font.pixelSize: 14
                                        font.bold: true
                                        color: Theme.textPrimary
                                    }
                                    Rectangle {
                                        visible: modelData.activeWorkspace !== "" && !modelData.disabled
                                        height: 16
                                        radius: 8
                                        implicitWidth: wsBadgeTxt.implicitWidth + 10
                                        color: Qt.rgba(Theme.accentSky.r, Theme.accentSky.g, Theme.accentSky.b, 0.3)
                                        Text {
                                            id: wsBadgeTxt
                                            anchors.centerIn: parent
                                            text: "WS " + modelData.activeWorkspace
                                            font.family: Theme.fontMono
                                            font.pixelSize: 9
                                            font.bold: true
                                            color: Theme.textPrimary
                                        }
                                    }
                                }

                                Text {
                                    Layout.alignment: Qt.AlignHCenter
                                    text: modelData.disabled
                                        ? "DISABLED"
                                        : `${modelData.width}×${modelData.height} @ ${Math.round(modelData.refreshRate)}Hz`
                                    font.family: Theme.fontMono
                                    font.pixelSize: 10
                                    color: modelData.disabled ? Theme.accentRose : Theme.textSecondary
                                }

                                Text {
                                    Layout.alignment: Qt.AlignHCenter
                                    text: modelData.mirrorOf && modelData.mirrorOf !== "none"
                                        ? `Mirror of ${modelData.mirrorOf}`
                                        : `Pos ${Math.round(modelData.x)}×${Math.round(modelData.y)} • ${modelData.scale}x`
                                    font.family: Theme.fontMono
                                    font.pixelSize: 9
                                    color: Theme.textMuted
                                }
                            }

                            MouseArea {
                                id: dragArea
                                anchors.fill: parent
                                cursorShape: Qt.SizeAllCursor
                                property real startMouseX: 0
                                property real startMouseY: 0
                                property real startMonX: 0
                                property real startMonY: 0
                                property real pendingX: 0
                                property real pendingY: 0
                                property bool moved: false

                                onPressed: mouse => {
                                    dialog.selectedIndex = index;
                                    const pt = mapToItem(arrangementCanvas, mouse.x, mouse.y);
                                    startMouseX = pt.x;
                                    startMouseY = pt.y;
                                    startMonX = modelData.x;
                                    startMonY = modelData.y;
                                    pendingX = modelData.x;
                                    pendingY = modelData.y;
                                    moved = false;
                                }

                                onPositionChanged: mouse => {
                                    if (!pressed || modelData.disabled) return;
                                    const pt = mapToItem(arrangementCanvas, mouse.x, mouse.y);
                                    const dx = (pt.x - startMouseX) / dialog.canvasScale;
                                    const dy = (pt.y - startMouseY) / dialog.canvasScale;

                                    let nextX = Math.round(startMonX + dx);
                                    let nextY = Math.round(startMonY + dy);

                                    // Smart edge snapping against other active monitors
                                    const snapThresh = 180;
                                    const myW = monTile.logicalW;
                                    const myH = monTile.logicalH;

                                    for (let j = 0; j < dialog.draftMonitors.length; j++) {
                                        if (j === index || dialog.draftMonitors[j].disabled) continue;
                                        const other = dialog.draftMonitors[j];
                                        const oEffW = (other.transform === 1 || other.transform === 3) ? other.height : other.width;
                                        const oEffH = (other.transform === 1 || other.transform === 3) ? other.width : other.height;
                                        const oW = oEffW / (other.scale || 1);
                                        const oH = oEffH / (other.scale || 1);

                                        if (Math.abs((nextX + myW) - other.x) < snapThresh) nextX = Math.round(other.x - myW);
                                        if (Math.abs(nextX - (other.x + oW)) < snapThresh) nextX = Math.round(other.x + oW);
                                        if (Math.abs(nextX - other.x) < snapThresh) nextX = Math.round(other.x);

                                        if (Math.abs((nextY + myH) - other.y) < snapThresh) nextY = Math.round(other.y - myH);
                                        if (Math.abs(nextY - (other.y + oH)) < snapThresh) nextY = Math.round(other.y + oH);
                                        if (Math.abs(nextY - other.y) < snapThresh) nextY = Math.round(other.y);
                                    }

                                    pendingX = nextX;
                                    pendingY = nextY;
                                    moved = true;
                                    monTile.x = dialog.originOffsetX + nextX * dialog.canvasScale;
                                    monTile.y = dialog.originOffsetY + nextY * dialog.canvasScale;
                                }

                                onReleased: {
                                    if (!modelData.disabled && moved) {
                                        const updated = dialog.draftMonitors.slice();
                                        const item = Object.assign({}, updated[index]);
                                        item.x = pendingX;
                                        item.y = pendingY;
                                        updated[index] = item;
                                        dialog.draftMonitors = updated;
                                        dialog.hasPendingChanges = true;
                                        dialog.normalizePositions();
                                    }
                                }
                            }
                        }
                    }
                }

                // ── Selected Monitor Inspector ──────────────────────────────
                Rectangle {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    radius: 16
                    color: Qt.rgba(255, 255, 255, 0.05)
                    border.color: Theme.borderDim
                    border.width: 1

                    readonly property var sel: (dialog.draftMonitors && dialog.selectedIndex < dialog.draftMonitors.length)
                        ? dialog.draftMonitors[dialog.selectedIndex]
                        : null

                    ColumnLayout {
                        anchors.fill: parent
                        anchors.margins: 16
                        spacing: 12
                        visible: parent.sel !== null

                        // Monitor title + Enable toggle + Mirror toggle
                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 10

                            ColumnLayout {
                                spacing: 1
                                Text {
                                    text: parent.parent.parent.sel ? `${parent.parent.parent.sel.name} — ${parent.parent.parent.sel.description}` : ""
                                    font.family: Theme.fontFamily
                                    font.pixelSize: 14
                                    font.bold: true
                                    color: Theme.textPrimary
                                }
                                Text {
                                    text: parent.parent.parent.sel
                                        ? `Current: ${parent.parent.parent.sel.mode}  |  Position: ${Math.round(parent.parent.parent.sel.x)}, ${Math.round(parent.parent.parent.sel.y)}`
                                        : ""
                                    font.family: Theme.fontMono
                                    font.pixelSize: 11
                                    color: Theme.textSecondary
                                }
                            }

                            Item { Layout.fillWidth: true }

                            // Enable / Disable button
                            Rectangle {
                                height: 30
                                radius: 15
                                implicitWidth: enableTxt.implicitWidth + 22
                                readonly property bool isDisabled: parent.parent.parent.sel ? parent.parent.parent.sel.disabled : false
                                color: isDisabled ? Qt.rgba(Theme.accentRose.r, Theme.accentRose.g, Theme.accentRose.b, 0.25) : Qt.rgba(Theme.accentEmerald.r, Theme.accentEmerald.g, Theme.accentEmerald.b, 0.20)
                                border.color: isDisabled ? Theme.accentRose : Theme.accentEmerald
                                border.width: 1

                                Text {
                                    id: enableTxt
                                    anchors.centerIn: parent
                                    text: parent.isDisabled ? "Disabled (Click to Enable)" : "Enabled"
                                    font.family: Theme.fontFamily
                                    font.pixelSize: 11
                                    font.bold: true
                                    color: Theme.textPrimary
                                }
                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        const cur = dialog.draftMonitors[dialog.selectedIndex];
                                        dialog.updateMonitorField(dialog.selectedIndex, "disabled", !cur.disabled);
                                    }
                                }
                            }
                        }

                        // Resolution & Refresh Rate row
                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 6

                            Text {
                                text: "RESOLUTION & REFRESH RATE"
                                font.family: Theme.fontMono
                                font.pixelSize: 10
                                font.bold: true
                                color: Theme.textMuted
                            }

                            Flickable {
                                Layout.fillWidth: true
                                height: 32
                                contentWidth: modesRow.implicitWidth
                                clip: true
                                flickableDirection: Flickable.HorizontalFlick

                                RowLayout {
                                    id: modesRow
                                    spacing: 6

                                    Repeater {
                                        model: (dialog.draftMonitors && dialog.selectedIndex < dialog.draftMonitors.length)
                                            ? dialog.draftMonitors[dialog.selectedIndex].availableModes.slice(0, 10)
                                            : []
                                        delegate: Rectangle {
                                            required property string modelData
                                            readonly property bool active: dialog.draftMonitors[dialog.selectedIndex]
                                                && dialog.draftMonitors[dialog.selectedIndex].mode === modelData
                                            height: 28
                                            radius: 14
                                            implicitWidth: modeLbl.implicitWidth + 18
                                            color: active ? Theme.accentSky : (modeArea.containsMouse ? Qt.rgba(255, 255, 255, 0.14) : Qt.rgba(255, 255, 255, 0.06))
                                            border.color: active ? Theme.accentSky : Theme.borderDim
                                            border.width: 1

                                            Text {
                                                id: modeLbl
                                                anchors.centerIn: parent
                                                text: modelData.replace("@", " @ ") + "Hz"
                                                font.family: Theme.fontMono
                                                font.pixelSize: 10
                                                font.bold: active
                                                color: active ? "#071018" : Theme.textPrimary
                                            }
                                            MouseArea {
                                                id: modeArea
                                                anchors.fill: parent
                                                hoverEnabled: true
                                                cursorShape: Qt.PointingHandCursor
                                                onClicked: dialog.updateMonitorField(dialog.selectedIndex, "mode", modelData)
                                            }
                                        }
                                    }
                                }
                            }
                        }

                        // Scale + Rotation + Mirror row
                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 20

                            // Scale
                            ColumnLayout {
                                spacing: 6
                                Text {
                                    text: "SCALE"
                                    font.family: Theme.fontMono
                                    font.pixelSize: 10
                                    font.bold: true
                                    color: Theme.textMuted
                                }
                                RowLayout {
                                    spacing: 6
                                    Repeater {
                                        model: [1, 1.25, 1.5, 1.75, 2]
                                        delegate: Rectangle {
                                            required property real modelData
                                            readonly property bool active: Boolean(dialog.draftMonitors[dialog.selectedIndex]
                                                && Math.abs(dialog.draftMonitors[dialog.selectedIndex].scale - modelData) < 0.02)
                                            height: 28
                                            radius: 14
                                            implicitWidth: scaleLbl.implicitWidth + 16
                                            color: active ? Theme.accentSky : Qt.rgba(255, 255, 255, 0.06)
                                            border.color: active ? Theme.accentSky : Theme.borderDim
                                            border.width: 1
                                            Text {
                                                id: scaleLbl
                                                anchors.centerIn: parent
                                                text: modelData + "x"
                                                font.family: Theme.fontMono
                                                font.pixelSize: 11
                                                font.bold: active
                                                color: active ? "#071018" : Theme.textPrimary
                                            }
                                            MouseArea {
                                                anchors.fill: parent
                                                cursorShape: Qt.PointingHandCursor
                                                onClicked: dialog.updateMonitorField(dialog.selectedIndex, "scale", modelData)
                                            }
                                        }
                                    }
                                }
                            }

                            // Transform / Rotation
                            ColumnLayout {
                                spacing: 6
                                Text {
                                    text: "ORIENTATION"
                                    font.family: Theme.fontMono
                                    font.pixelSize: 10
                                    font.bold: true
                                    color: Theme.textMuted
                                }
                                RowLayout {
                                    spacing: 6
                                    Repeater {
                                        model: [
                                            { val: 0, label: "0°" },
                                            { val: 1, label: "90°" },
                                            { val: 2, label: "180°" },
                                            { val: 3, label: "270°" }
                                        ]
                                        delegate: Rectangle {
                                            required property var modelData
                                            readonly property bool active: Boolean(dialog.draftMonitors[dialog.selectedIndex]
                                                && dialog.draftMonitors[dialog.selectedIndex].transform === modelData.val)
                                            height: 28
                                            radius: 14
                                            implicitWidth: rotLbl.implicitWidth + 16
                                            color: active ? Theme.accentSky : Qt.rgba(255, 255, 255, 0.06)
                                            border.color: active ? Theme.accentSky : Theme.borderDim
                                            border.width: 1
                                            Text {
                                                id: rotLbl
                                                anchors.centerIn: parent
                                                text: modelData.label
                                                font.family: Theme.fontMono
                                                font.pixelSize: 11
                                                font.bold: active
                                                color: active ? "#071018" : Theme.textPrimary
                                            }
                                            MouseArea {
                                                anchors.fill: parent
                                                cursorShape: Qt.PointingHandCursor
                                                onClicked: dialog.updateMonitorField(dialog.selectedIndex, "transform", modelData.val)
                                            }
                                        }
                                    }
                                }
                            }

                            Item { Layout.fillWidth: true }
                        }
                    }
                }

                // ── Footer Action Bar ───────────────────────────────────────
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 10

                    Text {
                        text: DisplayService.statusMessage !== ""
                            ? DisplayService.statusMessage
                            : (dialog.hasPendingChanges ? "Unsaved changes — click Apply Live or Save & Persist" : "Synced with Hyprland")
                        font.family: Theme.fontFamily
                        font.pixelSize: 11
                        color: DisplayService.statusMessage !== "" ? Theme.accentEmerald : (dialog.hasPendingChanges ? Theme.accentAmber : Theme.textMuted)
                    }

                    Item { Layout.fillWidth: true }

                    // Revert
                    Rectangle {
                        height: 34
                        radius: 17
                        implicitWidth: revertTxt.implicitWidth + 24
                        visible: dialog.hasPendingChanges
                        color: Qt.rgba(255, 255, 255, 0.08)
                        border.color: Theme.borderDim
                        border.width: 1
                        Text {
                            id: revertTxt
                            anchors.centerIn: parent
                            text: "Revert"
                            font.family: Theme.fontFamily
                            font.pixelSize: 12
                            font.bold: true
                            color: Theme.textPrimary
                        }
                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: dialog.loadFromService()
                        }
                    }

                    // Apply Live
                    Rectangle {
                        height: 34
                        radius: 17
                        implicitWidth: applyTxt.implicitWidth + 26
                        color: applyHover.containsMouse ? Qt.rgba(Theme.accentSky.r, Theme.accentSky.g, Theme.accentSky.b, 0.28) : Qt.rgba(Theme.accentSky.r, Theme.accentSky.g, Theme.accentSky.b, 0.16)
                        border.color: Theme.accentSky
                        border.width: 1
                        Text {
                            id: applyTxt
                            anchors.centerIn: parent
                            text: "Apply Live"
                            font.family: Theme.fontFamily
                            font.pixelSize: 12
                            font.bold: true
                            color: Theme.textPrimary
                        }
                        MouseArea {
                            id: applyHover
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                DisplayService.applyLive(dialog.draftMonitors);
                                dialog.hasPendingChanges = false;
                            }
                        }
                    }

                    // Save & Persist
                    Rectangle {
                        height: 34
                        radius: 17
                        implicitWidth: saveTxt.implicitWidth + 28
                        color: Theme.accentSky
                        Text {
                            id: saveTxt
                            anchors.centerIn: parent
                            text: DisplayService.saving ? "Saving..." : "Save & Persist"
                            font.family: Theme.fontFamily
                            font.pixelSize: 12
                            font.bold: true
                            color: "#071018"
                        }
                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                DisplayService.savePermanent(dialog.draftMonitors);
                                dialog.hasPendingChanges = false;
                            }
                        }
                    }
                }
            }
        }
    }
}
