import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import Quickshell
import Quickshell.Wayland
import "../theme"
import "../services"
import "../components"

PanelWindow {
    id: clipWindow

    visible: ShellState.clipboardOpen
    color: "transparent"

    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }

    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.namespace: "quickshell:clipboard"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: ShellState.clipboardOpen ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

    property string typeFilter: "all" // "all" | "text" | "image"
    property int selectedIndex: 0

    readonly property var filteredItems: {
        const list = ClipboardService.items || [];
        if (typeFilter === "all") return list;
        if (typeFilter === "image") return list.filter(i => i.type === "image");
        return list.filter(i => i.type !== "image");
    }

    readonly property string detectedHexColor: {
        if (ClipboardService.isImage) return "";
        const t = (ClipboardService.previewText || "").trim();
        if (/^#([0-9a-fA-F]{3}|[0-9a-fA-F]{6}|[0-9a-fA-F]{8})$/.test(t)) return t;
        return "";
    }

    onVisibleChanged: {
        if (visible) {
            searchInput.text = "";
            typeFilter = "all";
            selectedIndex = 0;
            ClipboardService.search("");
            ClipboardService.refresh();
            Qt.callLater(() => searchInput.forceActiveFocus());
        }
    }

    onFilteredItemsChanged: {
        if (filteredItems.length === 0) {
            selectedIndex = 0;
        } else if (selectedIndex >= filteredItems.length) {
            selectedIndex = filteredItems.length - 1;
            ClipboardService.selectItem(filteredItems[selectedIndex]);
        } else {
            ClipboardService.selectItem(filteredItems[selectedIndex]);
        }
    }

    function moveSelection(delta) {
        const len = filteredItems.length;
        if (len <= 0) return;
        selectedIndex = Math.max(0, Math.min(len - 1, selectedIndex + delta));
        ClipboardService.selectItem(filteredItems[selectedIndex]);
    }

    function copySelected() {
        if (filteredItems.length > 0 && selectedIndex >= 0 && selectedIndex < filteredItems.length) {
            const item = filteredItems[selectedIndex];
            if (item) ClipboardService.copyItem(item.id);
        }
    }

    function deleteSelected() {
        if (filteredItems.length > 0 && selectedIndex >= 0 && selectedIndex < filteredItems.length) {
            const item = filteredItems[selectedIndex];
            if (item) ClipboardService.deleteItem(item.id, item.text);
        }
    }

    // Backdrop dimmer
    MouseArea {
        anchors.fill: parent
        onClicked: ShellState.clipboardOpen = false
        Rectangle {
            anchors.fill: parent
            color: "#000000"
            opacity: clipWindow.visible ? 0.62 : 0.0
            Behavior on opacity { NumberAnimation { duration: 160 } }
        }
    }

    // ── Floating Stage ──────────────────────────────────────────────────────
    Item {
        id: stageRoot
        anchors.fill: parent

        ColumnLayout {
            anchors.centerIn: parent
            width: Math.min(parent.width - 80, 1020)
            spacing: 18

            // ── Floating Top Filter & Search Pill ───────────────────────────
            Rectangle {
                Layout.alignment: Qt.AlignHCenter
                height: 44
                radius: 22
                implicitWidth: Math.min(parent.width, topBarRow.implicitWidth + 24)
                color: ShellState.glassEnabled ? Qt.rgba(Theme.bgBase.r, Theme.bgBase.g, Theme.bgBase.b, 0.68) : Theme.bgModal
                border.color: Qt.rgba(1, 1, 1, 0.16)
                border.width: 1

                LiquidGlassSurface {
                    radius: 22
                    visible: ShellState.glassEnabled
                    accentColor: Theme.accentViolet
                    showShadow: true
                }

                RowLayout {
                    id: topBarRow
                    anchors.centerIn: parent
                    spacing: 8

                    Icon {
                        name: "copy"
                        size: 14
                        color: Theme.accentViolet
                        Layout.leftMargin: 4
                    }

                    // Filter Pills
                    Repeater {
                        model: [
                            { id: "all",   label: "All" },
                            { id: "text",  label: "Text" },
                            { id: "image", label: "Images" }
                        ]
                        delegate: Rectangle {
                            required property var modelData
                            readonly property bool active: clipWindow.typeFilter === modelData.id
                            height: 28
                            radius: 14
                            implicitWidth: fLbl.implicitWidth + 18
                            color: active ? Qt.rgba(1, 1, 1, 0.16) : (fHover.containsMouse ? Qt.rgba(1, 1, 1, 0.08) : "transparent")
                            border.color: active ? Qt.rgba(1, 1, 1, 0.75) : "transparent"
                            border.width: active ? 1.5 : 0

                            Text {
                                id: fLbl
                                anchors.centerIn: parent
                                text: modelData.label
                                font.family: Theme.fontFamily
                                font.pixelSize: 11
                                font.bold: active
                                color: active ? Theme.textPrimary : Theme.textSecondary
                            }
                            MouseArea {
                                id: fHover
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    clipWindow.typeFilter = modelData.id;
                                    clipWindow.selectedIndex = 0;
                                }
                            }
                        }
                    }

                    Rectangle { width: 1; height: 18; color: Qt.rgba(1, 1, 1, 0.16) }

                    // Search Input
                    Rectangle {
                        width: 240
                        height: 28
                        radius: 14
                        color: Qt.rgba(0, 0, 0, 0.35)
                        border.color: searchInput.activeFocus ? Theme.accentViolet : Qt.rgba(1, 1, 1, 0.12)
                        border.width: 1

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: 10
                            anchors.rightMargin: 10
                            spacing: 6
                            Text { text: "󰍉"; font.family: Theme.fontMono; font.pixelSize: 12; color: Theme.textMuted }
                            TextInput {
                                id: searchInput
                                Layout.fillWidth: true
                                color: Theme.textPrimary
                                font.family: Theme.fontFamily
                                font.pixelSize: 12
                                clip: true
                                onTextChanged: {
                                    ClipboardService.search(text);
                                    clipWindow.selectedIndex = 0;
                                    if (clipWindow.filteredItems.length > 0) {
                                        ClipboardService.selectItem(clipWindow.filteredItems[0]);
                                    }
                                }
                                Keys.onDownPressed: clipWindow.moveSelection(1)
                                Keys.onUpPressed: clipWindow.moveSelection(-1)
                                Keys.onReturnPressed: clipWindow.copySelected()
                                Keys.onDeletePressed: clipWindow.deleteSelected()
                                Keys.onPressed: event => {
                                    if (event.key === Qt.Key_PageDown) {
                                        event.accepted = true;
                                        clipWindow.moveSelection(5);
                                    } else if (event.key === Qt.Key_PageUp) {
                                        event.accepted = true;
                                        clipWindow.moveSelection(-5);
                                    }
                                }
                                Keys.onEscapePressed: {
                                    if (text !== "") text = "";
                                    else ShellState.clipboardOpen = false;
                                }
                                Text {
                                    anchors.fill: parent
                                    text: "Search clips..."
                                    color: Theme.textMuted
                                    font: parent.font
                                    visible: parent.text === ""
                                }
                            }
                        }
                    }

                    // Count badge
                    Text {
                        text: `${clipWindow.filteredItems.length}`
                        font.family: Theme.fontMono
                        font.pixelSize: 10
                        font.bold: true
                        color: Theme.textMuted
                        Layout.leftMargin: 2
                        Layout.rightMargin: 2
                    }

                    // Wipe All button
                    Rectangle {
                        height: 26
                        radius: 13
                        implicitWidth: wipeTxt.implicitWidth + 14
                        color: wipeHover.containsMouse ? Qt.rgba(Theme.accentRose.r, Theme.accentRose.g, Theme.accentRose.b, 0.28) : Qt.rgba(255, 255, 255, 0.06)
                        border.color: wipeHover.containsMouse ? Theme.accentRose : "transparent"
                        border.width: 1
                        Text {
                            id: wipeTxt
                            anchors.centerIn: parent
                            text: "Clear"
                            font.family: Theme.fontMono
                            font.pixelSize: 10
                            font.bold: true
                            color: wipeHover.containsMouse ? Theme.accentRose : Theme.textMuted
                        }
                        MouseArea {
                            id: wipeHover
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: ClipboardService.clearAll()
                        }
                    }

                    // Close X
                    Rectangle {
                        width: 26
                        height: 26
                        radius: 13
                        color: closeHover.containsMouse ? Qt.rgba(1, 0.35, 0.35, 0.28) : "transparent"
                        Text { anchors.centerIn: parent; text: "✕"; font.pixelSize: 11; color: Theme.textSecondary }
                        MouseArea {
                            id: closeHover
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: ShellState.clipboardOpen = false
                        }
                    }
                }
            }

            // ── Main Split: Left Vertical Curved-Arc Carousel + Right Preview ──
            RowLayout {
                Layout.fillWidth: true
                Layout.preferredHeight: 540
                spacing: 24

                // ── LEFT: Vertical Curved-Arc Carousel ──────────────────────
                Item {
                    id: arcViewport
                    Layout.preferredWidth: 430
                    Layout.fillHeight: true
                    clip: true

                    // Mouse wheel scrolling on the arc
                    MouseArea {
                        anchors.fill: parent
                        acceptedButtons: Qt.NoButton
                        onWheel: wheel => {
                            if (wheel.angleDelta.y < 0) clipWindow.moveSelection(1);
                            else if (wheel.angleDelta.y > 0) clipWindow.moveSelection(-1);
                        }
                    }

                    Text {
                        anchors.centerIn: parent
                        visible: clipWindow.filteredItems.length === 0
                        text: "No clipboard items"
                        font.family: Theme.fontFamily
                        font.pixelSize: 14
                        color: Theme.textMuted
                    }

                    Repeater {
                        model: clipWindow.filteredItems
                        delegate: Item {
                            id: arcItem
                            required property var modelData
                            required property int index

                            readonly property int diff: index - clipWindow.selectedIndex
                            readonly property int absDiff: Math.abs(diff)
                            readonly property bool isSelected: diff === 0
                            readonly property bool isImg: modelData.type === "image"

                            // Smooth circular arc math (bulges outward toward the right preview pane!)
                            readonly property real angleRad: Math.max(-1.25, Math.min(1.25, diff * 0.28))
                            readonly property real arcRadius: 210
                            readonly property real cardW: isSelected ? 344 : 310
                            readonly property real cardH: isSelected ? 76 : 62
                            readonly property real centerY: (arcViewport.height - cardH) / 2

                            // Visible window of +/- 4 items around selectedIndex (no edge overlap)
                            visible: absDiff <= 4

                            width: cardW
                            height: cardH
                            x: 10 + (Math.cos(angleRad) * arcRadius - (arcRadius - 54))
                            y: centerY + (diff * 73 - (diff === 0 ? 0 : (diff > 0 ? 1 : -1) * (absDiff * (absDiff - 1) * 3.5)))
                            z: 30 - absDiff

                            scale: isSelected ? 1.0 : Math.max(0.76, 1.0 - absDiff * 0.065)
                            opacity: isSelected ? 1.0 : Math.max(0.14, 0.92 - absDiff * 0.19)

                            Behavior on x { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
                            Behavior on y { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
                            Behavior on scale { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
                            Behavior on opacity { NumberAnimation { duration: 180 } }

                            // Subtle glow behind active arc card
                            Rectangle {
                                anchors.centerIn: parent
                                width: parent.width + 10
                                height: parent.height + 10
                                radius: 22
                                visible: isSelected
                                color: Theme.accentViolet
                                opacity: 0.16
                            }

                            Rectangle {
                                anchors.fill: parent
                                radius: isSelected ? 18 : 14
                                color: isSelected
                                    ? Qt.rgba(Theme.bgBase.r, Theme.bgBase.g, Theme.bgBase.b, 0.84)
                                    : Qt.rgba(Theme.bgBase.r, Theme.bgBase.g, Theme.bgBase.b, 0.62)
                                border.color: isSelected
                                    ? "#ffffff"
                                    : (itemHover.containsMouse ? Qt.rgba(1, 1, 1, 0.36) : Qt.rgba(1, 1, 1, 0.14))
                                border.width: isSelected ? 1.8 : 1
                                clip: true

                                RowLayout {
                                    anchors.fill: parent
                                    anchors.leftMargin: 12
                                    anchors.rightMargin: 12
                                    spacing: 10

                                    // Left icon or mini thumbnail
                                    Rectangle {
                                        width: isSelected ? 44 : 36
                                        height: isSelected ? 44 : 36
                                        radius: 10
                                        color: arcItem.isImg
                                            ? Qt.rgba(Theme.accentAmber.r, Theme.accentAmber.g, Theme.accentAmber.b, 0.18)
                                            : Qt.rgba(Theme.accentViolet.r, Theme.accentViolet.g, Theme.accentViolet.b, 0.18)
                                        border.color: arcItem.isImg
                                            ? Qt.rgba(Theme.accentAmber.r, Theme.accentAmber.g, Theme.accentAmber.b, 0.4)
                                            : Qt.rgba(Theme.accentViolet.r, Theme.accentViolet.g, Theme.accentViolet.b, 0.4)
                                        border.width: 1
                                        clip: true

                                        Image {
                                            anchors.fill: parent
                                            visible: arcItem.isImg && Boolean(modelData.thumb)
                                            source: modelData.thumb ? ("file://" + modelData.thumb) : ""
                                            fillMode: Image.PreserveAspectCrop
                                            asynchronous: true
                                        }

                                        Icon {
                                            anchors.centerIn: parent
                                            visible: !arcItem.isImg || !modelData.thumb
                                            name: arcItem.isImg ? "image" : "file-text"
                                            size: isSelected ? 17 : 14
                                            color: arcItem.isImg ? Theme.accentAmber : Theme.accentViolet
                                        }
                                    }

                                    // Snippet + Meta
                                    ColumnLayout {
                                        Layout.fillWidth: true
                                        spacing: 2

                                        Text {
                                            Layout.fillWidth: true
                                            text: arcItem.isImg
                                                ? (modelData.meta || "Image Clip")
                                                : ((modelData.text || "").replace(/\s+/g, " ").trim() || "(Empty)")
                                            font.family: Theme.fontFamily
                                            font.pixelSize: isSelected ? 13 : 12
                                            font.bold: isSelected
                                            color: isSelected ? "#ffffff" : Theme.textPrimary
                                            elide: Text.ElideRight
                                        }

                                        Text {
                                            Layout.fillWidth: true
                                            text: `#${modelData.id} • ${arcItem.isImg ? "IMAGE" : "TEXT"}`
                                            font.family: Theme.fontMono
                                            font.pixelSize: 10
                                            color: isSelected ? Theme.accentViolet : Theme.textMuted
                                            elide: Text.ElideRight
                                        }
                                    }

                                    // Quick Paste badge on selected
                                    Rectangle {
                                        visible: isSelected
                                        height: 24
                                        radius: 12
                                        implicitWidth: pasteLbl.implicitWidth + 14
                                        color: Qt.rgba(Theme.accentViolet.r, Theme.accentViolet.g, Theme.accentViolet.b, 0.25)
                                        border.color: Theme.accentViolet
                                        border.width: 1
                                        Text {
                                            id: pasteLbl
                                            anchors.centerIn: parent
                                            text: "↵ Copy"
                                            font.family: Theme.fontMono
                                            font.pixelSize: 10
                                            font.bold: true
                                            color: "#ffffff"
                                        }
                                    }
                                }

                                MouseArea {
                                    id: itemHover
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        if (isSelected) {
                                            ClipboardService.copyItem(modelData.id);
                                        } else {
                                            clipWindow.selectedIndex = index;
                                            ClipboardService.selectItem(modelData);
                                        }
                                    }
                                }
                            }
                        }
                    }
                }

                // ── RIGHT: Liquid Glass Live Preview Pane ───────────────────
                Rectangle {
                    id: previewCard
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    radius: 22
                    color: ShellState.glassEnabled ? Qt.rgba(Theme.bgBase.r, Theme.bgBase.g, Theme.bgBase.b, 0.62) : Theme.bgModal
                    border.color: Qt.rgba(1, 1, 1, 0.16)
                    border.width: 1
                    clip: true

                    LiquidGlassSurface {
                        radius: 22
                        visible: ShellState.glassEnabled
                        accentColor: Theme.accentViolet
                        showShadow: true
                    }

                    ColumnLayout {
                        anchors.fill: parent
                        anchors.margins: 20
                        spacing: 14

                        // Preview Header
                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 10

                            Rectangle {
                                width: 34
                                height: 34
                                radius: 10
                                color: Qt.rgba(Theme.accentViolet.r, Theme.accentViolet.g, Theme.accentViolet.b, 0.18)
                                border.color: Qt.rgba(Theme.accentViolet.r, Theme.accentViolet.g, Theme.accentViolet.b, 0.4)
                                border.width: 1
                                Icon {
                                    anchors.centerIn: parent
                                    name: ClipboardService.isImage ? "image" : "file-text"
                                    size: 16
                                    color: Theme.accentViolet
                                }
                            }

                            ColumnLayout {
                                Layout.fillWidth: true
                                spacing: 1
                                Text {
                                    text: ClipboardService.isImage
                                        ? "IMAGE PREVIEW"
                                        : (clipWindow.detectedHexColor !== "" ? "COLOR SWATCH" : "CLIPBOARD PREVIEW")
                                    font.family: Theme.fontMono
                                    font.pixelSize: 11
                                    font.bold: true
                                    color: Theme.accentViolet
                                }
                                Text {
                                    text: ClipboardService.selectedItem
                                        ? (`#${ClipboardService.selectedItem.id}` + (ClipboardService.selectedItem.meta ? ` • ${ClipboardService.selectedItem.meta}` : ""))
                                        : "Select a clip from the arc"
                                    font.family: Theme.fontMono
                                    font.pixelSize: 10
                                    color: Theme.textSecondary
                                    elide: Text.ElideRight
                                    Layout.fillWidth: true
                                }
                            }

                            // Delete button
                            Rectangle {
                                visible: ClipboardService.selectedItem !== null
                                height: 30
                                radius: 15
                                implicitWidth: delBtnTxt.implicitWidth + 18
                                color: delHover.containsMouse ? Qt.rgba(Theme.accentRose.r, Theme.accentRose.g, Theme.accentRose.b, 0.28) : Qt.rgba(255, 255, 255, 0.06)
                                border.color: delHover.containsMouse ? Theme.accentRose : Theme.borderDim
                                border.width: 1
                                Text {
                                    id: delBtnTxt
                                    anchors.centerIn: parent
                                    text: "Delete"
                                    font.family: Theme.fontFamily
                                    font.pixelSize: 11
                                    font.bold: true
                                    color: delHover.containsMouse ? Theme.accentRose : Theme.textSecondary
                                }
                                MouseArea {
                                    id: delHover
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: clipWindow.deleteSelected()
                                }
                            }

                            // Copy button
                            Rectangle {
                                visible: ClipboardService.selectedItem !== null
                                height: 30
                                radius: 15
                                implicitWidth: copyBtnTxt.implicitWidth + 22
                                color: Theme.accentViolet
                                Text {
                                    id: copyBtnTxt
                                    anchors.centerIn: parent
                                    text: ClipboardService.isImage ? "Copy Image" : "Copy Text"
                                    font.family: Theme.fontFamily
                                    font.pixelSize: 11
                                    font.bold: true
                                    color: "#071018"
                                }
                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: clipWindow.copySelected()
                                }
                            }
                        }

                        // Divider
                        Rectangle {
                            Layout.fillWidth: true
                            height: 1
                            color: Qt.rgba(1, 1, 1, 0.10)
                        }

                        // Preview Body
                        Item {
                            Layout.fillWidth: true
                            Layout.fillHeight: true

                            // 1. Image Preview
                            Item {
                                anchors.fill: parent
                                visible: ClipboardService.isImage

                                Image {
                                    anchors.fill: parent
                                    anchors.margins: 8
                                    source: ClipboardService.isImage ? ClipboardService.previewImagePath : ""
                                    fillMode: Image.PreserveAspectFit
                                    smooth: true
                                    asynchronous: true
                                }
                            }

                            // 2. Color Swatch Preview (when clip is a hex color)
                            ColumnLayout {
                                anchors.centerIn: parent
                                visible: !ClipboardService.isImage && clipWindow.detectedHexColor !== ""
                                spacing: 14

                                Rectangle {
                                    Layout.alignment: Qt.AlignHCenter
                                    width: 140
                                    height: 140
                                    radius: 28
                                    color: clipWindow.detectedHexColor || "#000000"
                                    border.color: Qt.rgba(1, 1, 1, 0.35)
                                    border.width: 2
                                }
                                Text {
                                    Layout.alignment: Qt.AlignHCenter
                                    text: clipWindow.detectedHexColor.toUpperCase()
                                    font.family: Theme.fontMono
                                    font.pixelSize: 22
                                    font.bold: true
                                    color: Theme.textPrimary
                                }
                            }

                            // 3. Text / Code Preview
                            Flickable {
                                id: textPreviewFlick
                                anchors.fill: parent
                                visible: !ClipboardService.isImage && clipWindow.detectedHexColor === ""
                                contentWidth: width
                                contentHeight: previewEdit.implicitHeight
                                clip: true
                                boundsBehavior: Flickable.StopAtBounds

                                ScrollBar.vertical: ScrollBar {
                                    active: true
                                    policy: textPreviewFlick.contentHeight > textPreviewFlick.height ? ScrollBar.AlwaysOn : ScrollBar.AsNeeded
                                }

                                TextEdit {
                                    id: previewEdit
                                    width: textPreviewFlick.width - 10
                                    text: ClipboardService.previewText || ""
                                    font.family: Theme.fontMono
                                    font.pixelSize: 12
                                    color: Theme.textPrimary
                                    wrapMode: TextEdit.Wrap
                                    readOnly: true
                                    selectByMouse: true
                                }
                            }
                        }

                        // Footer stats
                        RowLayout {
                            Layout.fillWidth: true
                            Text {
                                visible: !ClipboardService.isImage && ClipboardService.previewText.length > 0
                                text: `${ClipboardService.previewText.length} chars • ${ClipboardService.previewText.split("\n").length} lines`
                                font.family: Theme.fontMono
                                font.pixelSize: 10
                                color: Theme.textMuted
                            }
                            Item { Layout.fillWidth: true }
                            Text {
                                text: "↑↓ / Wheel Scroll Arc  •  ↵ Copy  •  Del Remove  •  Esc Close"
                                font.family: Theme.fontMono
                                font.pixelSize: 10
                                color: Theme.textMuted
                            }
                        }
                    }
                }
            }
        }
    }
}
