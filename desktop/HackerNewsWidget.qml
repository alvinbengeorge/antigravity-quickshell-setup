import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import "../theme"
import "../services"
import "../components"

DraggableWidget {
    id: root

    widgetKey: "hackerNews"
    cardWidth: 330
    fixedHeight: 268
    cardPadding: 12
    cardRadius: 16
    accentColor: Theme.accentAmber
    defaultX: 430
    defaultY: 360

    visible: !ShellState.liteMode && ShellState.desktopHnVisible

    property var stories: []
    property bool loading: false
    property string lastUpdated: "Never"

    function refresh() {
        if (hnProc.running) return;
        root.loading = true;
        hnProc.running = true;
    }

    Process {
        id: hnProc
        running: true
        command: [
            "python3", "-c",
            "import json, urllib.request, urllib.parse, concurrent.futures\n" +
            "def fetch(url):\n" +
            "    with urllib.request.urlopen(url, timeout=6) as r: return json.loads(r.read().decode())\n" +
            "ids = fetch('https://hacker-news.firebaseio.com/v0/topstories.json')[:6]\n" +
            "with concurrent.futures.ThreadPoolExecutor(max_workers=6) as ex:\n" +
            "    items = list(ex.map(lambda i: fetch(f'https://hacker-news.firebaseio.com/v0/item/{i}.json'), ids))\n" +
            "out = []\n" +
            "for it in items:\n" +
            "    if not it or 'title' not in it: continue\n" +
            "    u = it.get('url') or f\"https://news.ycombinator.com/item?id={it['id']}\"\n" +
            "    dom = urllib.parse.urlparse(u).netloc.replace('www.', '')\n" +
            "    out.append({'id': it['id'], 'title': it['title'], 'score': it.get('score', 0), 'comments': it.get('descendants', 0), 'url': u, 'domain': dom})\n" +
            "print(json.dumps(out[:5]))"
        ]
        stdout: StdioCollector {
            onStreamFinished: {
                root.loading = false;
                try {
                    const arr = JSON.parse(text.trim());
                    if (Array.isArray(arr)) {
                        root.stories = arr;
                        const now = new Date();
                        root.lastUpdated = String(now.getHours()).padStart(2, "0") + ":" + String(now.getMinutes()).padStart(2, "0");
                    }
                } catch(e) {}
            }
        }
    }

    Timer {
        interval: 900000 // 15 minutes
        running: root.visible
        repeat: true
        onTriggered: root.refresh()
    }

    ColumnLayout {
        width: parent.width
        height: parent.height
        spacing: 8

        // Header
        RowLayout {
            Layout.fillWidth: true
            spacing: 6

            Rectangle {
                width: 24
                height: 24
                radius: 12
                color: ShellState.plasticEnabled ? "transparent" : Qt.rgba(Theme.accentAmber.r, Theme.accentAmber.g, Theme.accentAmber.b, 0.14)
                border.color: ShellState.plasticEnabled ? "transparent" : Theme.accentAmber
                border.width: ShellState.plasticEnabled ? 0 : 1

                LiquidGlassSurface {
                    radius: 12
                    visible: ShellState.plasticEnabled
                    lightBackdrop: root.lightBackdrop
                    accentColor: Theme.accentAmber
                    showShadow: false
                }

                Text {
                    anchors.centerIn: parent
                    text: "Y"
                    font.family: Theme.fontMono
                    font.pixelSize: 11
                    font.bold: true
                    color: root.lightBackdrop ? Qt.darker(Theme.accentAmber, 2.0) : Theme.accentAmber
                }
            }

            ColumnLayout {
                spacing: 0
                Text {
                    text: "HACKER NEWS"
                    font.family: Theme.fontFamily
                    font.pixelSize: 11
                    font.bold: true
                    color: root.glassTextPrimary
                }
                Text {
                    text: root.loading ? "Fetching top stories..." : `Top ${root.stories.length} • ${root.lastUpdated}`
                    font.family: Theme.fontMono
                    font.pixelSize: 8
                    color: root.glassTextMuted
                }
            }

            Item { Layout.fillWidth: true }

            Rectangle {
                width: 22
                height: 22
                radius: 11
                color: refMouse.containsMouse ? root.glassInnerCardHoverBg : root.glassPillBg
                border.color: root.glassPillBorder
                border.width: 1

                Icon {
                    anchors.centerIn: parent
                    name: "refresh-cw"
                    size: 11
                    color: root.glassTextPrimary
                }

                MouseArea {
                    id: refMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.refresh()
                }
            }
        }

        // Story List
        ListView {
            Layout.fillWidth: true
            Layout.fillHeight: true
            clip: true
            spacing: 5
            model: root.stories

            delegate: Rectangle {
                required property var modelData
                required property int index
                width: ListView.view.width
                height: Math.max(36, storyCol.implicitHeight + 10)
                radius: 10
                color: sMouse.containsMouse ? root.glassInnerCardHoverBg : root.glassInnerCardBg
                border.color: sMouse.containsMouse ? Theme.accentAmber : root.glassInnerCardBorder
                border.width: 1

                MouseArea {
                    id: sMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    acceptedButtons: Qt.LeftButton | Qt.RightButton
                    cursorShape: Qt.PointingHandCursor
                    onClicked: mouse => {
                        if (mouse.button === Qt.RightButton) {
                            Quickshell.execDetached(["xdg-open", `https://news.ycombinator.com/item?id=${modelData.id}`]);
                        } else {
                            Quickshell.execDetached(["xdg-open", modelData.url]);
                        }
                    }
                }

                ColumnLayout {
                    id: storyCol
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    anchors.leftMargin: 8
                    anchors.rightMargin: 8
                    spacing: 2

                    Text {
                        Layout.fillWidth: true
                        text: `${index + 1}. ${modelData.title}`
                        font.family: Theme.fontFamily
                        font.pixelSize: 11
                        font.bold: true
                        color: root.glassTextPrimary
                        wrapMode: Text.Wrap
                        maximumLineCount: 2
                        elide: Text.ElideRight
                    }

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 8
                        Text {
                            text: modelData.domain || "news.ycombinator.com"
                            font.family: Theme.fontMono
                            font.pixelSize: 8
                            color: root.glassTextMuted
                            elide: Text.ElideRight
                            Layout.fillWidth: true
                        }
                        Text {
                            text: `▲ ${modelData.score}  💬 ${modelData.comments}`
                            font.family: Theme.fontMono
                            font.pixelSize: 8
                            color: root.lightBackdrop ? Qt.darker(Theme.accentAmber, 1.9) : Theme.accentAmber
                        }
                    }
                }
            }
        }
    }
}
