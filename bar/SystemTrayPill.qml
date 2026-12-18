import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Widgets
import Quickshell.Services.SystemTray
import "../theme"
import "../services"
import "../components"

Rectangle {
    id: root
    property var barWindow: null
    property var activeTrayItem: null
    property real menuAnchorX: 0
    property real menuAnchorY: 0
    property bool menuOpen: false

    height: 34
    radius: height / 2
    color: ShellState.appleGlassEnabled ? "transparent" : (ShellState.glassEnabled ? Qt.rgba(Theme.bgBase.r, Theme.bgBase.g, Theme.bgBase.b, 0.48) : Theme.bgPill)
    border.color: ShellState.glassEnabled ? "transparent" : Theme.borderDim
    border.width: ShellState.glassEnabled ? 0 : 1

    LiquidGlassSurface {
        id: glassBg
        radius: root.radius
        visible: ShellState.glassEnabled
        textProtection: true
        accentColor: Theme.accentCyan
    }

    visible: SystemTray.items.values.length > 0
    implicitWidth: trayRow.implicitWidth + 16

    function killTrayItem(item) {
        if (!item) return;
        const itemId = (item.id || "").toString();
        const itemTitle = (item.tooltipTitle || item.title || itemId).toString();
        const safeId = itemId.replace(/\\/g, "\\\\").replace(/"/g, '\\"');
        const safeTitle = itemTitle.replace(/\\/g, "\\\\").replace(/"/g, '\\"');

        const pyScript = `
import subprocess, re, sys, os, signal
target_id = "${safeId}"
target_title = "${safeTitle}"
killed = False
try:
    out = subprocess.check_output(["gdbus", "call", "--session", "--dest", "org.kde.StatusNotifierWatcher", "--object-path", "/StatusNotifierWatcher", "--method", "org.freedesktop.DBus.Properties.Get", "org.kde.StatusNotifierWatcher", "RegisteredStatusNotifierItems"], text=True)
    items = re.findall(r"'([^']+)'", out)
    for entry in items:
        if "/" not in entry:
            continue
        bus, path = entry.split("/", 1)
        path = "/" + path
        try:
            iid = subprocess.check_output(["gdbus", "call", "--session", "--dest", bus, "--object-path", path, "--method", "org.freedesktop.DBus.Properties.Get", "org.kde.StatusNotifierItem", "Id"], text=True, stderr=subprocess.DEVNULL)
            ititle = subprocess.check_output(["gdbus", "call", "--session", "--dest", bus, "--object-path", path, "--method", "org.freedesktop.DBus.Properties.Get", "org.kde.StatusNotifierItem", "Title"], text=True, stderr=subprocess.DEVNULL)
            if (target_id and target_id in iid) or (target_title and target_title in ititle):
                pid_out = subprocess.check_output(["gdbus", "call", "--session", "--dest", "org.freedesktop.DBus", "--object-path", "/org/freedesktop/DBus", "--method", "org.freedesktop.DBus.GetConnectionUnixProcessID", bus], text=True)
                m = re.search(r"uint32\\s+(\\d+)", pid_out)
                if m:
                    pid = int(m.group(1))
                    os.kill(pid, signal.SIGTERM)
                    killed = True
                    break
        except Exception:
            pass
except Exception:
    pass
if not killed:
    slug = re.sub(r"[^a-z0-9]+", "-", target_title.lower()).strip("-")
    for pat in [target_id, slug, target_title]:
        if pat and not pat.startswith("chrome_status_icon"):
            subprocess.call(["pkill", "-fi", pat])
            break
`;
        Quickshell.execDetached(["python3", "-c", pyScript]);
        OsdService.show("Killed " + itemTitle, "alert-triangle", Theme.accentRose);
        root.menuOpen = false;
    }

    QsMenuOpener {
        id: menuOpener
        menu: root.activeTrayItem && root.activeTrayItem.hasMenu ? root.activeTrayItem.menu : null
    }

    PopupWindow {
        id: trayPopup
        visible: root.menuOpen && root.barWindow !== null
        color: "transparent"

        anchor.window: root.barWindow
        anchor.rect.x: root.menuAnchorX
        anchor.rect.y: root.menuAnchorY
        anchor.gravity: Edges.Bottom | Edges.Right

        implicitWidth: 236
        implicitHeight: menuCard.implicitHeight

        Rectangle {
            id: menuCard
            width: parent.width
            implicitHeight: menuCol.implicitHeight + 16
            radius: 14
            color: ShellState.glassEnabled ? Qt.rgba(Theme.bgSurface.r, Theme.bgSurface.g, Theme.bgSurface.b, 0.92) : Theme.bgSurface
            border.color: Theme.borderActive
            border.width: 1

            LiquidGlassSurface {
                radius: menuCard.radius
                visible: ShellState.glassEnabled
                accentColor: Theme.accentCyan
            }

            ColumnLayout {
                id: menuCol
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.top: parent.top
                anchors.margins: 8
                spacing: 4

                // Header
                RowLayout {
                    Layout.fillWidth: true
                    Layout.leftMargin: 6
                    Layout.rightMargin: 4
                    Layout.topMargin: 2
                    Layout.bottomMargin: 4
                    spacing: 8

                    IconImage {
                        width: 16
                        height: 16
                        source: root.activeTrayItem ? (root.activeTrayItem.icon || "") : ""
                    }

                    Text {
                        Layout.fillWidth: true
                        text: root.activeTrayItem ? (root.activeTrayItem.tooltipTitle || root.activeTrayItem.title || root.activeTrayItem.id || "Tray App") : ""
                        color: Theme.textPrimary
                        font.family: Theme.fontFamily
                        font.pixelSize: 12
                        font.weight: Font.DemiBold
                        elide: Text.ElideRight
                    }

                    Rectangle {
                        width: 20
                        height: 20
                        radius: 6
                        color: closeMouse.containsMouse ? Theme.bgHover : "transparent"

                        Text {
                            anchors.centerIn: parent
                            text: "✕"
                            color: Theme.textMuted
                            font.pixelSize: 11
                        }

                        MouseArea {
                            id: closeMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.menuOpen = false
                        }
                    }
                }

                Rectangle {
                    Layout.fillWidth: true
                    height: 1
                    color: Theme.borderDim
                }

                // Native DBusMenu entries if exposed
                Repeater {
                    model: menuOpener.children

                    delegate: Item {
                        required property var modelData
                        Layout.fillWidth: true
                        implicitHeight: modelData.isSeparator ? 7 : 28

                        Rectangle {
                            visible: modelData.isSeparator
                            anchors.verticalCenter: parent.verticalCenter
                            anchors.left: parent.left
                            anchors.right: parent.right
                            anchors.leftMargin: 6
                            anchors.rightMargin: 6
                            height: 1
                            color: Theme.borderDim
                        }

                        Rectangle {
                            visible: !modelData.isSeparator
                            anchors.fill: parent
                            radius: 8
                            color: entryMouse.containsMouse && modelData.enabled ? Theme.bgHover : "transparent"

                            Text {
                                anchors.verticalCenter: parent.verticalCenter
                                anchors.left: parent.left
                                anchors.right: parent.right
                                anchors.leftMargin: 8
                                anchors.rightMargin: 8
                                text: modelData.text || ""
                                color: modelData.enabled ? Theme.textPrimary : Theme.textMuted
                                font.family: Theme.fontFamily
                                font.pixelSize: 12
                                elide: Text.ElideRight
                            }

                            MouseArea {
                                id: entryMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                enabled: modelData.enabled
                                cursorShape: modelData.enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                                onClicked: {
                                    modelData.triggered();
                                    root.menuOpen = false;
                                }
                            }
                        }
                    }
                }

                Rectangle {
                    visible: menuOpener.children.values.length > 0
                    Layout.fillWidth: true
                    height: 1
                    color: Theme.borderDim
                }

                // Open / Focus action
                Rectangle {
                    Layout.fillWidth: true
                    height: 28
                    radius: 8
                    color: openMouse.containsMouse ? Theme.bgHover : "transparent"

                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        anchors.left: parent.left
                        anchors.leftMargin: 8
                        text: "Open / Focus"
                        color: Theme.textPrimary
                        font.family: Theme.fontFamily
                        font.pixelSize: 12
                    }

                    MouseArea {
                        id: openMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            if (root.activeTrayItem) root.activeTrayItem.activate();
                            root.menuOpen = false;
                        }
                    }
                }

                // Kill Process action
                Rectangle {
                    Layout.fillWidth: true
                    height: 28
                    radius: 8
                    color: killMouse.containsMouse ? Qt.rgba(Theme.accentRose.r, Theme.accentRose.g, Theme.accentRose.b, 0.22) : Qt.rgba(Theme.accentRose.r, Theme.accentRose.g, Theme.accentRose.b, 0.10)
                    border.color: Qt.rgba(Theme.accentRose.r, Theme.accentRose.g, Theme.accentRose.b, 0.35)
                    border.width: 1

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 8
                        anchors.rightMargin: 8
                        spacing: 6

                        Text {
                            text: "✕"
                            color: Theme.accentRose
                            font.pixelSize: 11
                            font.weight: Font.Bold
                        }

                        Text {
                            Layout.fillWidth: true
                            text: "Kill Process"
                            color: Theme.accentRose
                            font.family: Theme.fontFamily
                            font.pixelSize: 12
                            font.weight: Font.DemiBold
                        }
                    }

                    MouseArea {
                        id: killMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.killTrayItem(root.activeTrayItem)
                    }
                }
            }
        }
    }

    RowLayout {
        id: trayRow
        anchors.centerIn: parent
        spacing: 8

        Repeater {
            model: SystemTray.items.values

            delegate: Item {
                id: trayDelegate
                width: 22
                height: 22

                LiquidGlassSurface {
                    radius: 6
                    visible: ShellState.plasticEnabled && itemMouse.containsMouse
                    accentColor: Theme.accentCyan
                    hovered: itemMouse.containsMouse
                    pressed: itemMouse.pressed
                    showShadow: false
                }

                Rectangle {
                    anchors.fill: parent
                    radius: 6
                    visible: !ShellState.plasticEnabled
                    color: itemMouse.containsMouse ? Theme.bgHover : "transparent"
                }

                MouseArea {
                    id: itemMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton

                    onClicked: mouse => {
                        if (mouse.button === Qt.LeftButton) {
                            root.menuOpen = false;
                            if (modelData.onlyMenu) {
                                const pt = trayDelegate.mapToItem(null, 0, trayDelegate.height + 6);
                                root.menuAnchorX = pt.x;
                                root.menuAnchorY = pt.y;
                                root.activeTrayItem = modelData;
                                root.menuOpen = true;
                            } else {
                                modelData.activate();
                            }
                        } else if (mouse.button === Qt.RightButton) {
                            if (root.menuOpen && root.activeTrayItem === modelData) {
                                root.menuOpen = false;
                            } else {
                                const pt = trayDelegate.mapToItem(null, 0, trayDelegate.height + 6);
                                root.menuAnchorX = pt.x;
                                root.menuAnchorY = pt.y;
                                root.activeTrayItem = modelData;
                                root.menuOpen = true;
                            }
                        } else if (mouse.button === Qt.MiddleButton) {
                            modelData.secondaryActivate();
                        }
                    }

                    IconImage {
                        anchors.centerIn: parent
                        width: 16
                        height: 16
                        source: modelData.icon || ""
                    }
                }
            }
        }
    }
}
