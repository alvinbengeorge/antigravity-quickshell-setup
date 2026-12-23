pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
    id: root

    property int cpuPercent: 0
    property int cpuTemp: 0
    property int gpu0Percent: -1
    property int gpu0Mhz: 0
    property int memPercent: 0
    property int swapPercent: 0
    property string netDown: "0B"
    property string netUp: "0B"
    property double uptimeSecs: 0
    property string uptimeStr: ""
    property string uptimeFull: ""
    property int dnfUpdates: -1
    property bool dnfChecking: false

    function refreshDnf() {
        if (dnfProc.running) return;
        root.dnfChecking = true;
        dnfProc.running = true;
    }

    Process {
        id: dnfProc
        running: false
        command: [
            "python3", "-c",
            "import re, subprocess\n" +
            "try:\n" +
            "    p = subprocess.run(['dnf', 'check-update', '-q', '--refresh'], stdin=subprocess.DEVNULL, capture_output=True, text=True, timeout=45)\n" +
            "    if p.returncode == 0:\n" +
            "        print(0)\n" +
            "    elif p.returncode == 100:\n" +
            "        lines = [l for l in p.stdout.splitlines() if re.match(r'^\\S+\\.(x86_64|noarch|aarch64|i686|src)\\s+\\S+\\s+\\S+$', l.strip())]\n" +
            "        print(len(lines))\n" +
            "    else:\n" +
            "        print(-1)\n" +
            "except Exception:\n" +
            "    print(-1)"
        ]
        stdout: StdioCollector {
            onStreamFinished: {
                root.dnfChecking = false;
                const n = parseInt(text.trim(), 10);
                if (!isNaN(n)) root.dnfUpdates = n;
            }
        }
    }

    Component.onCompleted: root.refreshDnf()

    Timer {
        id: dnfTimer
        interval: 1800000 // 30 minutes
        running: true
        repeat: true
        onTriggered: root.refreshDnf()
    }

    readonly property string rustBinary: Quickshell.env("HOME") + "/Desktop/personal/custom_quickshell/bin/fast_system_stats"

    Process {
        id: statProc
        running: false
        command: [root.rustBinary]
        stdout: StdioCollector {
            id: collector
            onStreamFinished: {
                try {
                    const text = collector.text.trim();
                    if (text.length > 0) {
                        const data = JSON.parse(text);
                        root.cpuPercent = data.cpu ?? 0;
                        root.cpuTemp = data.cpu_temp ?? 0;
                        root.gpu0Percent = data.gpu0_percent ?? -1;
                        root.gpu0Mhz = data.gpu0_mhz ?? 0;
                        root.memPercent = data.mem ?? 0;
                        root.swapPercent = data.swap ?? 0;
                        root.netDown = data.down ?? "0B";
                        root.netUp = data.up ?? "0B";
                        root.uptimeSecs = data.uptime_secs ?? 0;
                        root.uptimeStr = data.uptime_str ?? data.uptime ?? "";
                        root.uptimeFull = data.uptime_full ?? "";
                    }
                } catch (e) {
                    console.log("SystemStats parse error:", e);
                }
            }
        }
    }

    Timer {
        id: statTimer
        interval: 2500
        running: true
        repeat: true
        triggeredOnStart: true
        onTriggered: {
            if (!statProc.running) {
                statProc.running = true;
            }
        }
    }
}
