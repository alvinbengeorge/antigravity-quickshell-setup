import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import Quickshell
import "../theme"
import "../services"
import "../components"

DraggableWidget {
    id: root

    widgetKey: "pullRequests"
    cardWidth: 360
    fixedHeight: 260
    cardPadding: 12
    cardRadius: 16
    accentColor: Theme.accentViolet
    defaultX: boardItem ? Math.max(12, boardItem.width - 360 - 48) : 1512
    defaultY: ShellState.desktopClockVisible ? (76 + ShellState.desktopClockHeight + 14) : 76

    property bool alignLeft: false
    visible: !ShellState.liteMode && ShellState.desktopPullRequestsVisible

    ColumnLayout {
        id: contentCol
        width: parent.width
        height: parent.height
        spacing: 8

            // Header Section
            RowLayout {
                Layout.fillWidth: true
                spacing: 6

                // PR Branch Icon (Pixel Squircle in Material mode, Plastic Gem otherwise)
                Rectangle {
                    width: 26
                    height: 26
                    radius: 13
                    color: (ShellState.plasticEnabled || ShellState.materialEnabled) ? "transparent" : Qt.rgba(Theme.accentSky.r, Theme.accentSky.g, Theme.accentSky.b, 0.12)
                    border.color: (ShellState.plasticEnabled || ShellState.materialEnabled) ? "transparent" : Theme.accentSky
                    border.width: (ShellState.plasticEnabled || ShellState.materialEnabled) ? 0 : 1

                    MaterialShape {
                        anchors.fill: parent
                        visible: ShellState.materialEnabled
                        shapeType: "squircle"
                        fillColor: Theme.m3SecondaryContainer
                    }

                    LiquidGlassSurface {
                        radius: 13
                        visible: ShellState.plasticEnabled && !ShellState.materialEnabled
                        accentColor: Theme.accentSky
                        showShadow: false
                    }

                    Text {
                        anchors.centerIn: parent
                        text: "⎇"
                        font.pixelSize: 13
                        color: ShellState.materialEnabled ? Theme.m3OnSecondaryContainer : Theme.accentSky
                    }
                }

                // Title & Subtitle
                ColumnLayout {
                    spacing: 0
                    Text {
                        text: "PULL REQUESTS"
                        font.family: Theme.fontFamily
                        font.pixelSize: 11
                        font.bold: true
                        color: root.glassTextPrimary
                    }
                    Text {
                        text: !NetworkService.isOnline
                              ? ("Offline • " + GithubService.count + " cached")
                              : (GithubService.loading ? "Refreshing..." : (GithubService.count + " open • " + GithubService.lastUpdated))
                        font.family: Theme.fontMono
                        font.pixelSize: 8
                        color: !NetworkService.isOnline ? Theme.accentAmber : root.glassTextMuted
                    }
                }

                Item { Layout.fillWidth: true }

                // Count Badge
                Rectangle {
                    height: 18
                    implicitWidth: countText.implicitWidth + 10
                    radius: 9
                    color: root.glassPillBg
                    border.color: !NetworkService.isOnline ? Theme.accentAmber : (GithubService.count > 0 ? Theme.accentEmerald : root.glassPillBorder)
                    border.width: 1

                    Text {
                        id: countText
                        anchors.centerIn: parent
                        text: !NetworkService.isOnline ? (GithubService.count + " CACHED") : (GithubService.count + " OPEN")
                        font.family: Theme.fontMono
                        font.pixelSize: 8
                        font.bold: true
                        color: !NetworkService.isOnline ? Theme.accentAmber : (GithubService.count > 0 ? Theme.accentEmerald : root.glassTextMuted)
                    }
                }

                // Refresh Button
                Rectangle {
                    width: 22
                    height: 22
                    radius: 5
                    color: refreshMouse.containsMouse ? root.glassInnerCardHoverBg : root.glassPillBg
                    border.color: root.glassPillBorder
                    border.width: 1

                    Text {
                        anchors.centerIn: parent
                        text: "↻"
                        font.pixelSize: 11
                        font.bold: true
                        color: refreshMouse.containsMouse ? Theme.accentSky : root.glassTextSecondary

                        RotationAnimation on rotation {
                            running: GithubService.loading
                            loops: Animation.Infinite
                            from: 0
                            to: 360
                            duration: 1000
                        }
                    }

                    MouseArea {
                        id: refreshMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: GithubService.refresh(true)
                    }
                }

                // Open GitHub in browser button
                Rectangle {
                    width: 22
                    height: 22
                    radius: 5
                    color: ghMouse.containsMouse ? root.glassInnerCardHoverBg : root.glassPillBg
                    border.color: root.glassPillBorder
                    border.width: 1

                    Text {
                        anchors.centerIn: parent
                        text: "↗"
                        font.pixelSize: 10
                        font.bold: true
                        color: ghMouse.containsMouse ? Theme.accentViolet : root.glassTextSecondary
                    }

                    MouseArea {
                        id: ghMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: GithubService.openAllPrs()
                    }
                }
            }

            // Divider
            Rectangle {
                Layout.fillWidth: true
                height: 1
                color: root.glassInnerCardBorder
            }

            // Static-height Body (Empty State or Scrollable PR List)
            Item {
                id: prBodySlot
                Layout.fillWidth: true
                Layout.fillHeight: true

                // Empty State
                Item {
                    visible: GithubService.count === 0 && !GithubService.loading
                    anchors.fill: parent

                    ColumnLayout {
                        anchors.centerIn: parent
                        spacing: 4

                        Text {
                            Layout.alignment: Qt.AlignHCenter
                            text: "✓"
                            font.pixelSize: 18
                            color: Theme.accentEmerald
                        }

                        Text {
                            Layout.alignment: Qt.AlignHCenter
                            text: "All Caught Up"
                            font.family: Theme.fontFamily
                            font.pixelSize: 11
                            font.bold: true
                            color: root.glassTextPrimary
                        }

                        Text {
                            Layout.alignment: Qt.AlignHCenter
                            text: "No open pull requests"
                            font.family: Theme.fontMono
                            font.pixelSize: 9
                            color: root.glassTextMuted
                        }
                    }
                }

                // PR Scrollable List Container
                Item {
                    id: prListContainer
                    visible: GithubService.count > 0
                    anchors.fill: parent

                ListView {
                    id: prList
                    anchors.fill: parent
                    clip: true
                    spacing: 5
                    boundsBehavior: Flickable.StopAtBounds
                    model: GithubService.prs

                    ScrollBar.vertical: ScrollBar {
                        active: true
                        policy: prList.contentHeight > prList.height ? ScrollBar.AlwaysOn : ScrollBar.AsNeeded
                    }

                    delegate: Rectangle {
                        id: prCard
                        required property var modelData
                        required property int index

                        readonly property int _cnt: prList.count
                        width: prList.width - (prList.contentHeight > prList.height ? 8 : 0)
                        implicitHeight: cardCol.implicitHeight + 10
                        topLeftRadius: ShellState.materialEnabled ? (index === 0 ? Theme.m3RadiusInner : Theme.m3RadiusSmall) : 8
                        topRightRadius: ShellState.materialEnabled ? (index === 0 ? Theme.m3RadiusInner : Theme.m3RadiusSmall) : 8
                        bottomLeftRadius: ShellState.materialEnabled ? (index === _cnt - 1 ? Theme.m3RadiusInner : Theme.m3RadiusSmall) : 8
                        bottomRightRadius: ShellState.materialEnabled ? (index === _cnt - 1 ? Theme.m3RadiusInner : Theme.m3RadiusSmall) : 8
                        color: prItemMouse.containsMouse ? root.glassInnerCardHoverBg : root.glassInnerCardBg
                        border.color: ShellState.materialEnabled ? "transparent" : (prItemMouse.containsMouse ? Theme.accentSky : root.glassInnerCardBorder)
                        border.width: ShellState.materialEnabled ? 0 : 1

                        ColumnLayout {
                            id: cardCol
                            anchors.fill: parent
                            anchors.margins: 7
                            spacing: 3

                            // 1. PR Title First
                            RowLayout {
                                Layout.fillWidth: true
                                spacing: 4

                                Text {
                                    text: prCard.modelData.title ?? ""
                                    font.family: Theme.fontFamily
                                    font.pixelSize: 10
                                    font.bold: true
                                    color: prItemMouse.containsMouse ? root.glassTextPrimary : root.glassTextSecondary
                                    elide: Text.ElideRight
                                    Layout.fillWidth: true
                                }

                                // Draft Tag
                                Rectangle {
                                    visible: prCard.modelData.is_draft ?? false
                                    height: 12
                                    implicitWidth: draftText.implicitWidth + 6
                                    radius: 3
                                    color: Qt.rgba(Theme.accentAmber.r, Theme.accentAmber.g, Theme.accentAmber.b, 0.15)
                                    border.color: Theme.accentAmber
                                    border.width: 1

                                    Text {
                                        id: draftText
                                        anchors.centerIn: parent
                                        text: "DRAFT"
                                        font.family: Theme.fontMono
                                        font.pixelSize: 7
                                        font.bold: true
                                        color: Theme.accentAmber
                                    }
                                }

                                // CI Status Indicator: tick (green ✓), orange circle (●), or red X (✕)
                                Rectangle {
                                    id: ciBadge
                                    visible: prCard.modelData.ci_status && prCard.modelData.ci_status !== "none"
                                    width: 14
                                    height: 14
                                    radius: 7
                                    color: {
                                        const s = prCard.modelData.ci_status;
                                        if (s === "success") return Qt.rgba(Theme.accentEmerald.r, Theme.accentEmerald.g, Theme.accentEmerald.b, 0.16);
                                        if (s === "failure") return Qt.rgba(Theme.accentRose.r, Theme.accentRose.g, Theme.accentRose.b, 0.18);
                                        return Qt.rgba(Theme.accentAmber.r, Theme.accentAmber.g, Theme.accentAmber.b, 0.18);
                                    }
                                    border.color: {
                                        const s = prCard.modelData.ci_status;
                                        if (s === "success") return Theme.accentEmerald;
                                        if (s === "failure") return Theme.accentRose;
                                        return Theme.accentAmber;
                                    }
                                    border.width: 1

                                    Text {
                                        anchors.centerIn: parent
                                        anchors.verticalCenterOffset: prCard.modelData.ci_status === "pending" ? -0.5 : 0
                                        text: {
                                            const s = prCard.modelData.ci_status;
                                            if (s === "success") return "✓";
                                            if (s === "failure") return "✕";
                                            return "●";
                                        }
                                        font.pixelSize: prCard.modelData.ci_status === "pending" ? 6 : 8
                                        font.bold: true
                                        color: {
                                            const s = prCard.modelData.ci_status;
                                            if (s === "success") return Theme.accentEmerald;
                                            if (s === "failure") return Theme.accentRose;
                                            return Theme.accentAmber;
                                        }
                                    }
                                }
                            }

                            // 2. Repository & Metadata Second
                            RowLayout {
                                Layout.fillWidth: true
                                spacing: 4

                                Text {
                                    text: prCard.modelData.repo ?? ""
                                    font.family: Theme.fontMono
                                    font.pixelSize: 9
                                    font.bold: true
                                    color: Theme.accentSky
                                    elide: Text.ElideRight
                                    Layout.maximumWidth: 130
                                }

                                Text {
                                    text: "#" + (prCard.modelData.number ?? "")
                                    font.family: Theme.fontMono
                                    font.pixelSize: 9
                                    color: Theme.textMuted
                                }

                                Text {
                                    text: "•"
                                    font.pixelSize: 8
                                    color: Theme.textMuted
                                }

                                Text {
                                    text: prCard.modelData.updated_ago ?? ""
                                    font.family: Theme.fontMono
                                    font.pixelSize: 8
                                    color: Theme.textMuted
                                }

                                Item { Layout.fillWidth: true }

                                // Comments count
                                RowLayout {
                                    visible: prCard.modelData.comments > 0
                                    spacing: 2
                                    Icon {
                                        name: "message-square"
                                        size: 10
                                        color: Theme.textMuted
                                    }
                                    Text {
                                        text: String(prCard.modelData.comments ?? 0)
                                        font.family: Theme.fontMono
                                        font.pixelSize: 8
                                        color: Theme.textMuted
                                    }
                                }
                            }
                        }

                        MouseArea {
                            id: prItemMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                GithubService.openPr(prCard.modelData.url);
                            }
                        }
                    }
                }
            }
            }

            // Footer Section
            RowLayout {
                Layout.fillWidth: true
                spacing: 4

                Text {
                    text: "Click to open PR in browser"
                    font.family: Theme.fontMono
                    font.pixelSize: 8
                    color: root.glassTextMuted
                }

                Item { Layout.fillWidth: true }

                Rectangle {
                    height: 16
                    implicitWidth: allLinkText.implicitWidth + 8
                    radius: 3
                    color: allLinkMouse.containsMouse ? root.glassInnerCardHoverBg : "transparent"

                    Text {
                        id: allLinkText
                        anchors.centerIn: parent
                        text: "GitHub ↗"
                        font.family: Theme.fontMono
                        font.pixelSize: 8
                        font.bold: true
                        color: allLinkMouse.containsMouse ? Theme.accentSky : root.glassTextMuted
                    }

                    MouseArea {
                        id: allLinkMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: GithubService.openAllPrs()
                    }
                }
            }
        }
    }
