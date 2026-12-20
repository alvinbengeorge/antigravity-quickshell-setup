import QtQuick
import QtQuick.Window
import "../theme"
import "../services"

Item {
    id: root

    property real radius: height / 2
    property bool hovered: false
    property bool pressed: false
    property color baseColor: "transparent"
    property color accentColor: Theme.accentCyan
    property bool showShadow: true

    // Optional explicit screen-space coordinates (e.g. from DraggableWidget during 120fps drag)
    property real widgetX: -1
    property real widgetY: -1
    property bool forceAppleGlass: false
    property bool nested: false
    property bool popupSurface: false
    property bool textProtection: false
    property bool lightBackdrop: false

    readonly property bool isNestedChip: root.nested || (Math.min(root.width, root.height) > 0 && Math.min(root.width, root.height) <= 28)
    // Overlay popups/HUDs still run apple_glass.frag (with uPopupFrost) instead of falling back to plastic!
    readonly property bool isOverlayPopup: root.popupSurface || (root.widgetX < 0 && !root.forceAppleGlass && root.height > 60)
    readonly property bool useMaterial: ShellState.materialEnabled && !root.forceAppleGlass
    readonly property bool useAppleGlass: !root.useMaterial && (ShellState.appleGlassEnabled || root.forceAppleGlass) && !ShellState.liteMode && !root.isNestedChip
    readonly property bool useAppleNestedChip: !root.useMaterial && (ShellState.appleGlassEnabled || root.forceAppleGlass) && !ShellState.liteMode && root.isNestedChip
    property var _backdropProvider: null
    property real _mappedX: 0
    property real _mappedY: 0

    readonly property real effectiveX: root.widgetX >= 0 ? root.widgetX : root._mappedX
    readonly property real effectiveY: root.widgetY >= 0 ? root.widgetY : root._mappedY
    readonly property real regionLuma: WallpaperService.sampleRegionLuma(
        effectiveX, effectiveY, width, height,
        _backdropProvider ? Math.max(1, _backdropProvider.screenWidth) : 1920,
        _backdropProvider ? Math.max(1, _backdropProvider.screenHeight) : 1080
    )
    readonly property bool autoLightBackdrop: ShellState.appleGlassEnabled && (regionLuma > 0.48)
    readonly property bool effectiveLightBackdrop: root.lightBackdrop || root.autoLightBackdrop
    readonly property color adaptiveTextPrimary: effectiveLightBackdrop ? "#0F172A" : Theme.textPrimary
    readonly property color adaptiveTextSecondary: effectiveLightBackdrop ? "#1E293B" : Theme.textSecondary
    readonly property color adaptiveTextMuted: effectiveLightBackdrop ? "#1E293B" : Theme.textMuted

    function adaptiveAccent(darkBgColor) {
        return effectiveLightBackdrop ? Qt.darker(darkBgColor, 2.0) : darkBgColor;
    }

    anchors.fill: parent
    z: -1

    function updateMappedPos() {
        if (!root.visible || !root.useAppleGlass || root.widgetX >= 0) return;
        const win = root.Window.window;
        if (!win) return;
        const pt = root.mapToItem(null, 0, 0);
        root._mappedX = pt.x;
        root._mappedY = pt.y;
    }

    function ensureBackdrop() {
        if (!root.useAppleGlass) return;
        const win = root.Window.window;
        if (!win || !win.contentItem) return;

        if (!win._agBackdropProvider) {
            const comp = Qt.createComponent("WallpaperBackdropProvider.qml");
            if (comp.status === Component.Ready) {
                win._agBackdropProvider = comp.createObject(win.contentItem, { targetWindow: win });
            }
        }
        root._backdropProvider = win._agBackdropProvider || null;
        root.updateMappedPos();
    }

    onVisibleChanged: {
        if (visible) Qt.callLater(ensureBackdrop);
    }
    onUseAppleGlassChanged: {
        if (useAppleGlass) Qt.callLater(ensureBackdrop);
    }
    onWidthChanged: Qt.callLater(updateMappedPos)
    onHeightChanged: Qt.callLater(updateMappedPos)
    onXChanged: Qt.callLater(updateMappedPos)
    onYChanged: Qt.callLater(updateMappedPos)
    Component.onCompleted: Qt.callLater(ensureBackdrop)

    // ── Soft ambient depth shadow (hidden in flat M3 tonal elevation) ───
    Rectangle {
        anchors.fill: parent
        anchors.topMargin: root.useAppleGlass ? 2 : 1
        anchors.bottomMargin: root.useAppleGlass ? -2 : -1
        radius: root.radius
        visible: root.showShadow && !root.useAppleNestedChip && !root.useMaterial
        color: Qt.rgba(0, 0, 0, root.hovered ? (root.useAppleGlass ? 0.34 : 0.28) : (root.useAppleGlass ? 0.22 : 0.16))
        z: -2
        Behavior on color { ColorAnimation { duration: 150 } }
    }

    // ── Clean inner frosted chip (for nested pills inside Apple Glass) ──
    Rectangle {
        anchors.fill: parent
        radius: root.radius
        visible: root.useAppleNestedChip
        z: -1
        color: root.pressed
            ? Qt.rgba(root.accentColor.r, root.accentColor.g, root.accentColor.b, 0.28)
            : (root.effectiveLightBackdrop
                ? (root.hovered ? Qt.rgba(0.06, 0.09, 0.16, 0.18) : Qt.rgba(0.06, 0.09, 0.16, 0.10))
                : (root.hovered ? Qt.rgba(1, 1, 1, 0.16) : Qt.rgba(1, 1, 1, 0.09)))
        border.color: root.hovered
            ? Qt.rgba(root.accentColor.r, root.accentColor.g, root.accentColor.b, 0.55)
            : (root.effectiveLightBackdrop ? Qt.rgba(0.06, 0.09, 0.16, 0.22) : Qt.rgba(1, 1, 1, 0.20))
        border.width: 1
        Behavior on color { ColorAnimation { duration: 140 } }
        Behavior on border.color { ColorAnimation { duration: 140 } }
    }

    // ── Mode 3: Material Design 3 (Surface Container Ladder + State Layer) ─
    Rectangle {
        id: materialSurface
        anchors.fill: parent
        radius: root.radius
        visible: root.useMaterial
        z: -1
        readonly property color m3Container: root.isOverlayPopup
            ? Theme.m3SurfaceHighest
            : (root.isNestedChip ? Theme.m3SurfaceHigh : (root.showShadow ? Theme.m3Surface : Theme.m3SurfaceLow))

        color: Qt.rgba(m3Container.r, m3Container.g, m3Container.b, root.isOverlayPopup ? 0.99 : 0.97)
        border.color: root.isOverlayPopup ? Theme.m3OutlineVariant : (root.hovered ? Theme.m3Outline : "transparent")
        border.width: (root.isOverlayPopup || root.hovered) ? 1 : 0

        Behavior on color { ColorAnimation { duration: 180; easing.type: Easing.OutCubic } }
        Behavior on radius { SpringAnimation { spring: 4.5; damping: 0.42; epsilon: 0.1 } }

        // Official M3 State Layer (onSurface @ 8% hover / 12% pressed)
        Rectangle {
            anchors.fill: parent
            radius: parent.radius
            color: Qt.rgba(
                Theme.textPrimary.r,
                Theme.textPrimary.g,
                Theme.textPrimary.b,
                root.pressed ? 0.12 : (root.hovered ? 0.08 : 0.0)
            )
            Behavior on color { ColorAnimation { duration: 120 } }
        }
    }

    // ── Mode 1: Plastic Shader ──────────────────────────────────────────
    ShaderEffect {
        id: plasticEffect
        anchors.fill: parent
        z: -1
        visible: !root.useMaterial && !root.useAppleGlass && !root.useAppleNestedChip

        property color uBaseColor: root.baseColor
        property color uAccentColor: root.accentColor
        property vector2d uSize: Qt.vector2d(Math.max(1, root.width), Math.max(1, root.height))
        property real uRadius: root.radius
        property real uHover: root.hovered ? 1.0 : 0.0
        property real uPressed: root.pressed ? 1.0 : 0.0

        Behavior on uHover { NumberAnimation { duration: 160 } }
        Behavior on uPressed { NumberAnimation { duration: 100 } }
        Behavior on uAccentColor { ColorAnimation { duration: 750; easing.type: Easing.OutCubic } }
        Behavior on uBaseColor { ColorAnimation { duration: 500; easing.type: Easing.OutCubic } }

        fragmentShader: Qt.resolvedUrl("liquid_glass.frag.qsb")
    }

    // ── Mode 2: Actual Apple Liquid Glass Shader (Snell + Dispersion) ───
    ShaderEffect {
        id: appleGlassEffect
        anchors.fill: parent
        z: -1
        visible: root.useAppleGlass && root._backdropProvider !== null

        property variant uBackdrop: root._backdropProvider ? root._backdropProvider.backdropSource : null
        property color uAccentColor: root.accentColor
        property color uTintColor: root.effectiveLightBackdrop ? Qt.rgba(0.95, 0.97, 1.0, 1.0) : Theme.bgModal
        property vector4d uRect: Qt.vector4d(root.effectiveX, root.effectiveY, Math.max(1, root.width), Math.max(1, root.height))
        property vector2d uScreenSize: Qt.vector2d(
            root._backdropProvider ? Math.max(1, root._backdropProvider.screenWidth) : 1920,
            root._backdropProvider ? Math.max(1, root._backdropProvider.screenHeight) : 1080
        )
        property vector2d uSize: Qt.vector2d(Math.max(1, root.width), Math.max(1, root.height))
        property real uRadius: root.radius
        property real uHover: root.hovered ? 1.0 : 0.0
        property real uPressed: root.pressed ? 1.0 : 0.0
        property real uPopupFrost: root.isOverlayPopup ? 0.72 : (root.textProtection ? 0.34 : 0.0)

        Behavior on uHover { NumberAnimation { duration: 160 } }
        Behavior on uPressed { NumberAnimation { duration: 100 } }
        Behavior on uAccentColor { ColorAnimation { duration: 750; easing.type: Easing.OutCubic } }

        fragmentShader: Qt.resolvedUrl("apple_glass.frag.qsb")
    }
}
