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
    readonly property color glassInnerCardBg: ShellState.materialEnabled
        ? Theme.m3SurfaceHigh
        : (lightBackdrop ? Qt.rgba(1, 1, 1, 0.36) : Theme.bgCard)
    readonly property color glassInnerCardHoverBg: ShellState.materialEnabled
        ? Theme.m3SurfaceHighest
        : (lightBackdrop ? Qt.rgba(1, 1, 1, 0.56) : Theme.bgHover)
    readonly property color glassInnerCardBorder: ShellState.materialEnabled
        ? "transparent"
        : (lightBackdrop ? Qt.rgba(0.06, 0.09, 0.16, 0.18) : Theme.borderDim)
    readonly property color glassPillBg: ShellState.materialEnabled
        ? Theme.m3PrimaryContainer
        : (lightBackdrop ? Qt.rgba(1, 1, 1, 0.42) : Theme.bgPill)
    readonly property color glassPillBorder: ShellState.materialEnabled
        ? "transparent"
        : (lightBackdrop ? Qt.rgba(0.06, 0.09, 0.16, 0.20) : Theme.borderDim)
    readonly property real effectiveRadius: ShellState.materialEnabled ? Theme.m3RadiusCard : root.cardRadius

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
        if (!root.boardItem || ShellState.widgetsLocked) return;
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
        if (!root.isDragging || !root.boardItem || ShellState.widgetsLocked) return;
        const p = sourceItem.mapToItem(root.boardItem, mx, my);
        let nx = root.clampX(dragController.startX + (p.x - dragController.pressMouseX));
        let ny = root.clampY(dragController.startY + (p.y - dragController.pressMouseY));
        let snappedX = -1;
        let snappedY = -1;
        const threshold = 14;

        // Magnetic snap targets: screen edges, centers & visible sibling widgets
        const xTargets = [12, 24, 48, Math.round(root.maxAllowedX), Math.round((root.boardItem.width - root.width) / 2)];
        const yTargets = [56, 76, Math.round(root.maxAllowedY), Math.round((root.boardItem.height - root.height) / 2)];
        const guideXForTarget = [12, 24, 48, Math.round(root.maxAllowedX + root.width), Math.round(root.boardItem.width / 2)];
        const guideYForTarget = [56, 76, Math.round(root.maxAllowedY + root.height), Math.round(root.boardItem.height / 2)];

        const siblings = root.boardItem.children || [];
        for (let i = 0; i < siblings.length; i++) {
            const sib = siblings[i];
            if (!sib || sib === root || !sib.visible || sib.widgetKey === undefined) continue;
            // Left align, right align, place next to right/left edge (14px gap)
            xTargets.push(Math.round(sib.x), Math.round(sib.x + sib.width - root.width), Math.round(sib.x + sib.width + 14), Math.round(sib.x - root.width - 14));
            guideXForTarget.push(Math.round(sib.x), Math.round(sib.x + sib.width), Math.round(sib.x + sib.width + 14), Math.round(sib.x - 14));
            // Top align, bottom align, place below/above (14px gap)
            yTargets.push(Math.round(sib.y), Math.round(sib.y + sib.height - root.height), Math.round(sib.y + sib.height + 14), Math.round(sib.y - root.height - 14));
            guideYForTarget.push(Math.round(sib.y), Math.round(sib.y + sib.height), Math.round(sib.y + sib.height + 14), Math.round(sib.y - 14));
        }

        let bestDx = threshold + 1;
        for (let i = 0; i < xTargets.length; i++) {
            const d = Math.abs(nx - xTargets[i]);
            if (d < bestDx) { bestDx = d; nx = root.clampX(xTargets[i]); snappedX = guideXForTarget[i]; }
        }
        let bestDy = threshold + 1;
        for (let i = 0; i < yTargets.length; i++) {
            const d = Math.abs(ny - yTargets[i]);
            if (d < bestDy) { bestDy = d; ny = root.clampY(yTargets[i]); snappedY = guideYForTarget[i]; }
        }

        if (root.boardItem.snapGuideX !== undefined) root.boardItem.snapGuideX = snappedX;
        if (root.boardItem.snapGuideY !== undefined) root.boardItem.snapGuideY = snappedY;
        root.dragX = nx;
        root.dragY = ny;
    }

    function endDrag() {
        if (root.boardItem) {
            if (root.boardItem.snapGuideX !== undefined) root.boardItem.snapGuideX = -1;
            if (root.boardItem.snapGuideY !== undefined) root.boardItem.snapGuideY = -1;
        }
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
        radius: root.effectiveRadius
        Behavior on radius { SpringAnimation { spring: 4.2; damping: 0.40; epsilon: 0.1 } }

        // Smoked dark frosted glass (or transparent when real optical glass refracts / Material draws tonal ladder)
        color: ((root.opticalGlass || ShellState.appleGlassEnabled || ShellState.materialEnabled) && ShellState.glassEnabled)
            ? "transparent"
            : Qt.rgba(
                Theme.bgBase.r,
                Theme.bgBase.g,
                Theme.bgBase.b,
                ShellState.glassEnabled ? 0.56 : 0.90
            )
        border.color: root.isDragging
            ? root.accentColor
            : (((root.opticalGlass || ShellState.appleGlassEnabled || ShellState.materialEnabled) && ShellState.glassEnabled)
                ? "transparent"
                : (ShellState.glassEnabled
                    ? Qt.rgba(root.accentColor.r, root.accentColor.g, root.accentColor.b, 0.38)
                    : Theme.borderGlow))
        border.width: root.isDragging ? 1.5 : (ShellState.materialEnabled ? 0 : 1)

        LiquidGlassSurface {
            radius: root.effectiveRadius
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
