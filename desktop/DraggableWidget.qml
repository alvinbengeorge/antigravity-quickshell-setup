import QtQuick
import "../theme"
import "../services"
import "../components"

Item {
    id: root

    required property string widgetKey
    required property Item boardItem
    property real cardWidth: 360
    property real fixedHeight: 0
    property real cardPadding: 14
    property real cardRadius: 18
    property color accentColor: Theme.accentCyan
    property real defaultX: 48
    property real defaultY: 76
    property bool opticalGlass: false
    property bool isDragging: false
    property real dragX: 0
    property real dragY: 0

    // Adaptive Apple Glass foreground contrast based on local wallpaper luminance behind this widget
    readonly property real regionLuma: WallpaperService.sampleRegionLuma(
        x, y, cardWidth, height,
        boardItem ? boardItem.width : 1920,
        boardItem ? boardItem.height : 1080
    )
    readonly property bool lightBackdrop: ShellState.appleGlassEnabled && (regionLuma > 0.48)
    readonly property color glassTextPrimary: lightBackdrop ? "#0F172A" : Theme.textPrimary
    readonly property color glassTextSecondary: lightBackdrop ? "#1E293B" : Theme.textSecondary
    readonly property color glassTextMuted: lightBackdrop ? "#334155" : Theme.textMuted
    readonly property color glassInnerCardBg: lightBackdrop ? Qt.rgba(1, 1, 1, 0.36) : Theme.bgCard
    readonly property color glassInnerCardHoverBg: lightBackdrop ? Qt.rgba(1, 1, 1, 0.56) : Theme.bgHover
    readonly property color glassInnerCardBorder: lightBackdrop ? Qt.rgba(0.06, 0.09, 0.16, 0.18) : Theme.borderDim
    readonly property color glassPillBg: lightBackdrop ? Qt.rgba(1, 1, 1, 0.42) : Theme.bgPill
    readonly property color glassPillBorder: lightBackdrop ? Qt.rgba(0.06, 0.09, 0.16, 0.20) : Theme.borderDim

    default property alias content: innerSlot.data

    signal dragActivated(Item widget)

    readonly property var savedPos: ShellState.getWidgetPosition(root.widgetKey)
    readonly property real maxAllowedX: boardItem ? Math.max(12, boardItem.width - root.width - 12) : 1400
    readonly property real maxAllowedY: boardItem ? Math.max(56, boardItem.height - root.height - 12) : 900

    function clampX(val) {
        return Math.max(12, Math.min(root.maxAllowedX, Math.round(val)));
    }

    function clampY(val) {
        return Math.max(56, Math.min(root.maxAllowedY, Math.round(val)));
    }

    x: isDragging ? dragX : clampX(savedPos !== null ? savedPos.x : defaultX)
    y: isDragging ? dragY : clampY(savedPos !== null ? savedPos.y : defaultY)

    Behavior on x {
        enabled: !root.isDragging
        NumberAnimation { duration: 160; easing.type: Easing.OutQuad }
    }
    Behavior on y {
        enabled: !root.isDragging
        NumberAnimation { duration: 160; easing.type: Easing.OutQuad }
    }

    width: root.cardWidth
    height: mainCard.implicitHeight
    implicitWidth: root.cardWidth
    implicitHeight: mainCard.implicitHeight

    function beginDrag(sourceItem, mx, my) {
        if (!root.boardItem) return;
        const p = sourceItem.mapToItem(root.boardItem, mx, my);
        dragController.pressMouseX = p.x;
        dragController.pressMouseY = p.y;
        dragController.startX = root.x;
        dragController.startY = root.y;
        root.dragX = root.x;
        root.dragY = root.y;
        root.isDragging = true;
        root.dragActivated(root);
    }

    function updateDrag(sourceItem, mx, my) {
        if (!root.isDragging || !root.boardItem) return;
        const p = sourceItem.mapToItem(root.boardItem, mx, my);
        root.dragX = root.clampX(dragController.startX + (p.x - dragController.pressMouseX));
        root.dragY = root.clampY(dragController.startY + (p.y - dragController.pressMouseY));
    }

    function endDrag() {
        if (!root.isDragging) return;
        root.isDragging = false;
        ShellState.setWidgetPosition(root.widgetKey, root.dragX, root.dragY);
    }

    QtObject {
        id: dragController
        property real pressMouseX: 0
        property real pressMouseY: 0
        property real startX: 0
        property real startY: 0
    }

    Rectangle {
        id: mainCard
        width: root.cardWidth
        implicitHeight: root.fixedHeight > 0 ? root.fixedHeight : (gripBar.height + Math.max(40, innerSlot.implicitHeight) + root.cardPadding + 4)
        height: implicitHeight
        radius: root.cardRadius

        // Smoked dark frosted glass (or transparent when real optical glass refracts the backdrop)
        color: ((root.opticalGlass || ShellState.appleGlassEnabled) && ShellState.glassEnabled)
            ? "transparent"
            : Qt.rgba(
                Theme.bgBase.r,
                Theme.bgBase.g,
                Theme.bgBase.b,
                ShellState.glassEnabled ? 0.56 : 0.90
            )
        border.color: root.isDragging
            ? root.accentColor
            : (((root.opticalGlass || ShellState.appleGlassEnabled) && ShellState.glassEnabled)
                ? "transparent"
                : (ShellState.glassEnabled
                    ? Qt.rgba(root.accentColor.r, root.accentColor.g, root.accentColor.b, 0.38)
                    : Theme.borderGlow))
        border.width: root.isDragging ? 1.5 : 1

        LiquidGlassSurface {
            radius: root.cardRadius
            visible: ShellState.glassEnabled
            accentColor: root.accentColor
            hovered: root.isDragging || gripMouse.containsMouse
            pressed: root.isDragging
            widgetX: root.x
            widgetY: root.y
            forceAppleGlass: root.opticalGlass
            showShadow: true
        }

        // Background drag catch-all (behind interactive controls in innerSlot)
        MouseArea {
            id: bgDragMouse
            anchors.fill: parent
            z: 0
            preventStealing: true
            acceptedButtons: Qt.LeftButton | Qt.RightButton
            cursorShape: root.isDragging ? Qt.ClosedHandCursor : Qt.OpenHandCursor
            onPressed: mouse => {
                if (mouse.button === Qt.RightButton) {
                    const p = bgDragMouse.mapToItem(root.boardItem, mouse.x, mouse.y);
                    ShellState.openDesktopMenu(p ? p.x : (root.x + mouse.x), p ? p.y : (root.y + mouse.y));
                    return;
                }
                root.beginDrag(bgDragMouse, mouse.x, mouse.y);
            }
            onPositionChanged: mouse => { if (pressed && (mouse.buttons & Qt.LeftButton)) root.updateDrag(bgDragMouse, mouse.x, mouse.y); }
            onReleased: root.endDrag()
            onCanceled: root.endDrag()
        }

        // Top Drag Handle Grip (double-click to reset position)
        Item {
            id: gripBar
            anchors.top: parent.top
            anchors.left: parent.left
            anchors.right: parent.right
            height: 18
            z: 2

            Rectangle {
                anchors.centerIn: parent
                width: root.isDragging || gripMouse.containsMouse ? 56 : 38
                height: 4
                radius: 2
                color: (root.isDragging || gripMouse.containsMouse) ? root.accentColor : Theme.textMuted
                opacity: (root.isDragging || gripMouse.containsMouse) ? 0.95 : 0.45

                Behavior on width { NumberAnimation { duration: 120 } }
                Behavior on opacity { NumberAnimation { duration: 120 } }
            }

            MouseArea {
                id: gripMouse
                anchors.fill: parent
                hoverEnabled: true
                preventStealing: true
                acceptedButtons: Qt.LeftButton | Qt.RightButton
                cursorShape: root.isDragging ? Qt.ClosedHandCursor : Qt.SizeAllCursor
                onPressed: mouse => {
                    if (mouse.button === Qt.RightButton) {
                        const p = gripMouse.mapToItem(root.boardItem, mouse.x, mouse.y);
                        ShellState.openDesktopMenu(p ? p.x : (root.x + mouse.x), p ? p.y : (root.y + mouse.y));
                        return;
                    }
                    root.beginDrag(gripMouse, mouse.x, mouse.y);
                }
                onPositionChanged: mouse => { if (pressed && (mouse.buttons & Qt.LeftButton)) root.updateDrag(gripMouse, mouse.x, mouse.y); }
                onReleased: root.endDrag()
                onCanceled: root.endDrag()
                onDoubleClicked: mouse => {
                    if (mouse.button === Qt.LeftButton) {
                        root.isDragging = false;
                        ShellState.resetWidgetPosition(root.widgetKey);
                    }
                }
            }
        }

        Item {
            id: innerSlot
            anchors.top: gripBar.bottom
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.leftMargin: root.cardPadding
            anchors.rightMargin: root.cardPadding
            anchors.topMargin: 2
            implicitHeight: children.length > 0 ? children[0].implicitHeight : 0
            height: root.fixedHeight > 0 ? Math.max(40, root.fixedHeight - gripBar.height - root.cardPadding - 4) : implicitHeight
            z: 1
        }
    }
}
