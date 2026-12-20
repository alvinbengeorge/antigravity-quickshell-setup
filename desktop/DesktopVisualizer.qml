import QtQuick
import Quickshell
import Quickshell.Wayland
import "../theme"
import "../services"

PanelWindow {
    id: visWin

    readonly property bool isActive: !ShellState.liteMode
        && ShellState.desktopVisualizerVisible
        && MediaService.isPlaying

    visible: visContent.opacity > 0.01

    anchors {
        bottom: true
        left: true
        right: true
    }

    implicitHeight: 150

    color: "transparent"
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.namespace: "quickshell:desktop:visualizer"
    WlrLayershell.layer: WlrLayer.Overlay

    // Purely visual — 100% click-through across the entire screen
    mask: Region {}

    Item {
        id: visContent
        anchors.fill: parent
        opacity: visWin.isActive ? 1.0 : 0.0
        Behavior on opacity { NumberAnimation { duration: 480; easing.type: Easing.OutCubic } }

        ShaderEffect {
            id: edgeGlow
            anchors.fill: parent

            property real uTime: 0.0
            property real uBass: AudioVisualizerService.b0
            property real uLowMid: AudioVisualizerService.b1
            property real uMid: AudioVisualizerService.b2
            property real uTreble: AudioVisualizerService.b3
            property real uStyleMode: ShellState.materialEnabled
                ? 3.0
                : (ShellState.appleGlassEnabled ? 2.0 : (ShellState.plasticEnabled ? 1.0 : 0.0))
            property vector2d uResolution: Qt.vector2d(Math.max(1, width), Math.max(1, height))
            property color uAccentA: Theme.accentCyan
            property color uAccentB: Theme.accentViolet

            Behavior on uBass { NumberAnimation { duration: 65; easing.type: Easing.OutQuad } }
            Behavior on uLowMid { NumberAnimation { duration: 75; easing.type: Easing.OutQuad } }
            Behavior on uMid { NumberAnimation { duration: 85; easing.type: Easing.OutQuad } }
            Behavior on uTreble { NumberAnimation { duration: 55; easing.type: Easing.OutQuad } }

            NumberAnimation on uTime {
                from: 0
                to: 1000
                duration: 1000000
                loops: Animation.Infinite
                running: visWin.isActive
            }

            fragmentShader: Qt.resolvedUrl("audio_edge_glow.frag.qsb")
        }
    }
}
