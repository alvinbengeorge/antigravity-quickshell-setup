import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import Quickshell
import Quickshell.Wayland
import "../theme"
import "../services"
import "../components"

PanelWindow {
    id: whWin

    visible: ShellState.wallhavenOpen
    color: "transparent"

    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }

    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.namespace: "quickshell:wallhaven"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: ShellState.wallhavenOpen ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None

    // Dim backdrop (click outside to close)
    Rectangle {
        anchors.fill: parent
        color: Qt.rgba(0, 0, 0, 0.42)
        MouseArea {
            anchors.fill: parent
            onClicked: ShellState.wallhavenOpen = false
        }
    }

    Shortcut {
        sequence: "Escape"
        enabled: ShellState.wallhavenOpen
        onActivated: ShellState.wallhavenOpen = false
    }

    Rectangle {
        id: card
        anchors.centerIn: parent
        width: Math.min(960, whWin.width - 80)
        height: Math.min(640, whWin.height - 96)
        radius: ShellState.materialEnabled ? Theme.m3RadiusCard : 22

        color: ShellState.materialEnabled
            ? Theme.m3Surface
            : (ShellState.appleGlassEnabled
                ? "transparent"
                : (ShellState.glassEnabled ? Qt.rgba(Theme.bgModal.r, Theme.bgModal.g, Theme.bgModal.b, 0.90) : Theme.bgModal))
        border.color: (ShellState.appleGlassEnabled || ShellState.materialEnabled) ? "transparent" : Theme.borderGlow
        border.width: (ShellState.appleGlassEnabled || ShellState.materialEnabled) ? 0 : 1

        LiquidGlassSurface {
            id: glass
            radius: card.radius
            visible: ShellState.glassEnabled && !ShellState.materialEnabled
            popupSurface: true
            accentColor: Theme.accentCyan
            showShadow: true
        }

        // Absorb clicks inside modal
        MouseArea { anchors.fill: parent }

        ColumnLayout {
            anchors.fill: parent
            anchors.margins: 18
            spacing: 12

            // Header + Search Bar
            RowLayout {
                Layout.fillWidth: true
                spacing: 10

                Rectangle {
                    width: 34; height: 34; radius: 17
                    color: ShellState.materialEnabled ? Theme.m3PrimaryContainer : Qt.rgba(Theme.accentCyan.r, Theme.accentCyan.g, Theme.accentCyan.b, 0.16)
                    border.color: ShellState.materialEnabled ? "transparent" : glass.adaptiveAccent(Theme.accentCyan)
                    border.width: ShellState.materialEnabled ? 0 : 1
                    Icon { anchors.centerIn: parent; name: "image"; size: 16; color: ShellState.materialEnabled ? Theme.m3OnPrimaryContainer : glass.adaptiveAccent(Theme.accentCyan) }
                }

                Text {
                    text: "WALLHAVEN"
                    font.family: Theme.fontFamily
                    font.pixelSize: 14
                    font.bold: true
                    color: glass.adaptiveTextPrimary
                }

                // Search Input
                Rectangle {
                    Layout.fillWidth: true
                    height: 36
                    radius: 18
                    color: glass.effectiveLightBackdrop ? Qt.rgba(0.06, 0.09, 0.16, 0.08) : Qt.rgba(1, 1, 1, 0.07)
                    border.color: searchField.activeFocus
                        ? glass.adaptiveAccent(Theme.accentCyan)
                        : (glass.effectiveLightBackdrop ? Qt.rgba(0.06, 0.09, 0.16, 0.14) : Qt.rgba(1, 1, 1, 0.12))
                    border.width: 1

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 12
                        anchors.rightMargin: 10
                        spacing: 8

                        Icon { name: "search"; size: 13; color: glass.adaptiveTextMuted }

                        TextInput {
                            id: searchField
                            Layout.fillWidth: true
                            color: glass.adaptiveTextPrimary
                            font.family: Theme.fontFamily
                            font.pixelSize: 12
                            clip: true
                            selectByMouse: true
                            text: WallhavenService.query
                            onAccepted: WallhavenService.search(text, 1)

                            Text {
                                anchors.fill: parent
                                visible: !searchField.text
                                text: "Search wallpapers (e.g. cyberpunk, minimal, landscape)..."
                                color: glass.adaptiveTextMuted
                                font: searchField.font
                                verticalAlignment: Text.AlignVCenter
                            }
                        }
                    }
                }

                Rectangle {
                    width: 32; height: 32; radius: 16
                    color: refM.containsMouse ? Qt.rgba(1, 1, 1, 0.14) : (glass.effectiveLightBackdrop ? Qt.rgba(0.06, 0.09, 0.16, 0.08) : Qt.rgba(1, 1, 1, 0.06))
                    Icon { anchors.centerIn: parent; name: "refresh-cw"; size: 13; color: glass.adaptiveTextPrimary }
                    MouseArea {
                        id: refM; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                        onClicked: WallhavenService.search(searchField.text, WallhavenService.page)
                    }
                }

                Rectangle {
                    width: 32; height: 32; radius: 16
                    color: clsM.containsMouse ? Qt.rgba(1, 1, 1, 0.14) : "transparent"
                    Icon { anchors.centerIn: parent; name: "x"; size: 15; color: glass.adaptiveTextMuted }
                    MouseArea {
                        id: clsM; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                        onClicked: ShellState.wallhavenOpen = false
                    }
                }
            }

            // Filter Bar (Sort + Categories)
            RowLayout {
                Layout.fillWidth: true
                spacing: 6

                Repeater {
                    model: [
                        { key: "toplist",    label: "Top" },
                        { key: "hot",        label: "Hot" },
                        { key: "date_added", label: "Latest" },
                        { key: "random",     label: "Random" }
                    ]
                    delegate: Rectangle {
                        required property var modelData
                        readonly property bool active: WallhavenService.sorting === modelData.key
                        height: 26; radius: 13
                        implicitWidth: sLbl.implicitWidth + 18
                        color: active
                            ? (ShellState.materialEnabled ? Theme.m3PrimaryContainer : Qt.rgba(Theme.accentCyan.r, Theme.accentCyan.g, Theme.accentCyan.b, 0.22))
                            : (sM.containsMouse ? Qt.rgba(1, 1, 1, 0.10) : Qt.rgba(1, 1, 1, 0.04))
                        border.color: ShellState.materialEnabled ? "transparent" : (active ? glass.adaptiveAccent(Theme.accentCyan) : Qt.rgba(1, 1, 1, 0.10))
                        border.width: ShellState.materialEnabled ? 0 : 1
                        Text {
                            id: sLbl; anchors.centerIn: parent
                            text: modelData.label; font.family: Theme.fontMono; font.pixelSize: 10; font.bold: active
                            color: active ? (ShellState.materialEnabled ? Theme.m3OnPrimaryContainer : glass.adaptiveAccent(Theme.accentCyan)) : glass.adaptiveTextSecondary
                        }
                        MouseArea { id: sM; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: WallhavenService.setSorting(modelData.key) }
                    }
                }

                Item { width: 12 }

                Repeater {
                    model: [
                        { key: "110", label: "Gen + Anime" },
                        { key: "100", label: "General" },
                        { key: "010", label: "Anime" },
                        { key: "111", label: "All" }
                    ]
                    delegate: Rectangle {
                        required property var modelData
                        readonly property bool active: WallhavenService.categories === modelData.key
                        height: 26; radius: 13
                        implicitWidth: cLbl.implicitWidth + 16
                        color: active
                            ? (ShellState.materialEnabled ? Theme.m3SecondaryContainer : Qt.rgba(Theme.accentViolet.r, Theme.accentViolet.g, Theme.accentViolet.b, 0.22))
                            : (cM.containsMouse ? Qt.rgba(1, 1, 1, 0.10) : Qt.rgba(1, 1, 1, 0.04))
                        border.color: ShellState.materialEnabled ? "transparent" : (active ? glass.adaptiveAccent(Theme.accentViolet) : Qt.rgba(1, 1, 1, 0.10))
                        border.width: ShellState.materialEnabled ? 0 : 1
                        Text {
                            id: cLbl; anchors.centerIn: parent
                            text: modelData.label; font.family: Theme.fontMono; font.pixelSize: 10; font.bold: active
                            color: active ? (ShellState.materialEnabled ? Theme.m3OnSecondaryContainer : glass.adaptiveAccent(Theme.accentViolet)) : glass.adaptiveTextSecondary
                        }
                        MouseArea { id: cM; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: WallhavenService.setCategories(modelData.key) }
                    }
                }

                Item { Layout.fillWidth: true }

                Text {
                    text: WallhavenService.loading ? "Searching..." : (WallhavenService.errorText.length > 0 ? WallhavenService.errorText : (WallhavenService.results.length + " results • SFW 1080p+"))
                    font.family: Theme.fontMono
                    font.pixelSize: 9
                    color: WallhavenService.errorText.length > 0 ? Theme.accentRose : glass.adaptiveTextMuted
                }
            }

            // Thumbnail Grid
            Item {
                Layout.fillWidth: true
                Layout.fillHeight: true

                GridView {
                    id: whGrid
                    anchors.fill: parent
                    clip: true
                    cellWidth: Math.floor(width / 4)
                    cellHeight: Math.round((cellWidth - 10) * 0.62) + 10
                    model: WallhavenService.results

                    delegate: Item {
                        required property var modelData
                        width: whGrid.cellWidth
                        height: whGrid.cellHeight

                        readonly property bool isDownloading: WallhavenService.downloadingId === modelData.id
                        readonly property bool isSaved: WallhavenService.isDownloaded(modelData.id)

                        Rectangle {
                            anchors.fill: parent
                            anchors.margins: 5
                            radius: ShellState.materialEnabled ? Theme.m3RadiusInner : 12
                            clip: true
                            color: Qt.rgba(0, 0, 0, 0.30)
                            border.color: tMouse.containsMouse ? glass.adaptiveAccent(Theme.accentCyan) : Qt.rgba(1, 1, 1, 0.12)
                            border.width: tMouse.containsMouse ? 2 : 1

                            Image {
                                anchors.fill: parent
                                source: modelData.thumb || ""
                                fillMode: Image.PreserveAspectCrop
                                asynchronous: true
                                cache: true
                            }

                            // Hover / status overlay
                            Rectangle {
                                anchors.fill: parent
                                color: Qt.rgba(0, 0, 0, isDownloading ? 0.56 : (tMouse.containsMouse ? 0.28 : 0.0))
                                Behavior on color { ColorAnimation { duration: 120 } }

                                Text {
                                    anchors.centerIn: parent
                                    visible: isDownloading || tMouse.containsMouse
                                    text: isDownloading ? "DOWNLOADING..." : (isSaved ? "APPLY" : "DOWNLOAD & APPLY")
                                    font.family: Theme.fontMono
                                    font.pixelSize: 9
                                    font.bold: true
                                    color: "#FFFFFF"
                                }
                            }

                            // Resolution badge
                            Rectangle {
                                anchors.left: parent.left
                                anchors.bottom: parent.bottom
                                anchors.margins: 6
                                height: 18
                                radius: 6
                                implicitWidth: resTxt.implicitWidth + 10
                                color: Qt.rgba(0, 0, 0, 0.65)
                                Text {
                                    id: resTxt; anchors.centerIn: parent
                                    text: modelData.resolution || ""
                                    font.family: Theme.fontMono; font.pixelSize: 8; color: "#F8FAFC"
                                }
                            }

                            // Saved / Favorites badge
                            Rectangle {
                                anchors.right: parent.right
                                anchors.top: parent.top
                                anchors.margins: 6
                                height: 18
                                radius: 6
                                implicitWidth: favTxt.implicitWidth + 10
                                color: isSaved ? Qt.rgba(Theme.accentEmerald.r, Theme.accentEmerald.g, Theme.accentEmerald.b, 0.85) : Qt.rgba(0, 0, 0, 0.65)
                                Text {
                                    id: favTxt; anchors.centerIn: parent
                                    text: isSaved ? "SAVED" : ("♥ " + (modelData.favorites || 0))
                                    font.family: Theme.fontMono; font.pixelSize: 8; font.bold: isSaved
                                    color: isSaved ? "#0F172A" : "#F8FAFC"
                                }
                            }

                            MouseArea {
                                id: tMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: WallhavenService.downloadAndApply(modelData)
                            }
                        }
                    }
                }

                Text {
                    anchors.centerIn: parent
                    visible: !WallhavenService.loading && WallhavenService.results.length === 0
                    text: WallhavenService.errorText.length > 0 ? WallhavenService.errorText : "No wallpapers found"
                    font.family: Theme.fontMono
                    font.pixelSize: 12
                    color: glass.adaptiveTextMuted
                }
            }

            // Pagination Footer
            RowLayout {
                Layout.fillWidth: true
                spacing: 8

                Text {
                    text: "Click any wallpaper to download to ~/Pictures/Wallpapers & apply"
                    font.family: Theme.fontMono
                    font.pixelSize: 9
                    color: glass.adaptiveTextMuted
                    Layout.fillWidth: true
                }

                Rectangle {
                    width: 64; height: 26; radius: 13
                    opacity: WallhavenService.page > 1 ? 1.0 : 0.4
                    color: prevM.containsMouse && WallhavenService.page > 1 ? Qt.rgba(1, 1, 1, 0.14) : Qt.rgba(1, 1, 1, 0.06)
                    Text { anchors.centerIn: parent; text: "← Prev"; font.family: Theme.fontMono; font.pixelSize: 9; font.bold: true; color: glass.adaptiveTextPrimary }
                    MouseArea {
                        id: prevM; anchors.fill: parent; hoverEnabled: true; enabled: WallhavenService.page > 1; cursorShape: Qt.PointingHandCursor
                        onClicked: WallhavenService.search(searchField.text, WallhavenService.page - 1)
                    }
                }

                Text {
                    text: `Page ${WallhavenService.page} / ${WallhavenService.lastPage}`
                    font.family: Theme.fontMono
                    font.pixelSize: 10
                    font.bold: true
                    color: glass.adaptiveTextPrimary
                }

                Rectangle {
                    width: 64; height: 26; radius: 13
                    opacity: WallhavenService.page < WallhavenService.lastPage ? 1.0 : 0.4
                    color: nextM.containsMouse && WallhavenService.page < WallhavenService.lastPage ? Qt.rgba(1, 1, 1, 0.14) : Qt.rgba(1, 1, 1, 0.06)
                    Text { anchors.centerIn: parent; text: "Next →"; font.family: Theme.fontMono; font.pixelSize: 9; font.bold: true; color: glass.adaptiveTextPrimary }
                    MouseArea {
                        id: nextM; anchors.fill: parent; hoverEnabled: true; enabled: WallhavenService.page < WallhavenService.lastPage; cursorShape: Qt.PointingHandCursor
                        onClicked: WallhavenService.search(searchField.text, WallhavenService.page + 1)
                    }
                }
            }
        }
    }
}
