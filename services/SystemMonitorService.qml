pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
    id: root

    property var cpu: ({
        percent: 0,
        cores: 1,
        load_1: 0,
        load_5: 0,
        load_15: 0
    })

    property var ram: ({
        total_mb: 0,
        used_mb: 0,
        free_mb: 0,
        avail_mb: 0,
        cached_mb: 0,
        shmem_mb: 0,
        used_percent: 0,
        avail_percent: 0
    })

    property var swap: ({
        total_mb: 0,
        used_mb: 0,
        free_mb: 0,
        used_percent: 0
    })

    property var net: ({
        iface: "--",
        ip: "--",
        down_str: "0 B/s",
        up_str: "0 B/s",
        rx_total: "0 MB",
        tx_total: "0 MB",
        rx_kb: 0,
        tx_kb: 0
    })
    property var _prevNet: null

    property var groups: []
    property var topByMem: []
    property var topByCpu: []
    property var topBySwap: []

    property var cpuHistory: []
    property var ramHistory: []
    property var swapHistory: []
    property var netHistory: []
    property var gpu0History: []
    readonly property int maxHistory: 32

    property var inspectedProcess: ({})

    property bool loading: false
    property string lastUpdated: "Just now"
    property string activeTab: "ram" // "ram", "cpu", "swap", "groups"
    property string searchQuery: ""

    readonly property string binPath: Quickshell.env("HOME") + "/Desktop/personal/custom_quickshell/bin/system_monitor"

    // ── Telemetry Data Query Process ─────────────────────────────────────────
    Process {
        id: dataProc
        running: false
        command: [root.binPath, "data"]
        stdout: StdioCollector {
            id: dataCollector
            onStreamFinished: {
                root.loading = false;
                try {
                    const raw = dataCollector.text.trim();
                    if (raw.length > 0) {
                        const data = JSON.parse(raw);
                        if (data.cpu) {
                            root.cpu = data.cpu;
                            const nextCpu = root.cpuHistory.slice(-(root.maxHistory - 1));
                            nextCpu.push(Number(data.cpu.percent || 0));
                            root.cpuHistory = nextCpu;
                        }
                        if (data.ram) {
                            root.ram = data.ram;
                            const nextRam = root.ramHistory.slice(-(root.maxHistory - 1));
                            nextRam.push(Number(data.ram.used_percent || 0));
                            root.ramHistory = nextRam;
                        }
                        if (data.swap) {
                            root.swap = data.swap;
                            const nextSwap = root.swapHistory.slice(-(root.maxHistory - 1));
                            nextSwap.push(Number(data.swap.used_percent || 0));
                            root.swapHistory = nextSwap;
                        }
                        root.groups = data.groups ?? [];
                        root.topByMem = data.top_by_mem ?? [];
                        root.topByCpu = data.top_by_cpu ?? [];
                        root.topBySwap = data.top_by_swap ?? [];

                        const nextGpu = root.gpu0History.slice(-(root.maxHistory - 1));
                        nextGpu.push(Math.max(0, Number(SystemStats.gpu0Percent || 0)));
                        root.gpu0History = nextGpu;

                        const now = new Date();
                        const h = String(now.getHours()).padStart(2, '0');
                        const m = String(now.getMinutes()).padStart(2, '0');
                        const s = String(now.getSeconds()).padStart(2, '0');
                        root.lastUpdated = `${h}:${m}:${s}`;
                    }
                } catch(e) {
                    console.log("[SystemMonitorService] Error parsing telemetry:", e);
                }
            }
        }
    }

    // ── Kill Process ─────────────────────────────────────────────────────────
    Process {
        id: killProc
        running: false
        stdout: StdioCollector {
            onStreamFinished: {
                // Refresh list right after kill
                root.refresh();
            }
        }
    }

    function killProcess(pid, force) {
        if (!pid) return;
        killProc.command = [root.binPath, "kill", String(pid), force ? "1" : "0"];
        killProc.running = true;
    }

    // ── Drop Caches ──────────────────────────────────────────────────────────
    Process {
        id: dropCachesProc
        running: false
        stdout: StdioCollector {
            onStreamFinished: {
                root.refresh();
            }
        }
    }

    function dropCaches() {
        // Run sync and attempt drop caches
        dropCachesProc.command = [root.binPath, "drop_caches"];
        dropCachesProc.running = true;
    }

    // ── Launch btop in Kitty ─────────────────────────────────────────────────
    Process {
        id: btopProc
        running: false
        command: ["kitty", "-e", "btop"]
    }

    function openBtop() {
        btopProc.running = false;
        btopProc.running = true;
    }

    // ── Full Process Detail Inspector (/proc + ps) ───────────────────────────
    Process {
        id: inspectProc
        running: false
        stdout: StdioCollector {
            id: inspectCollector
            onStreamFinished: {
                try {
                    const raw = inspectCollector.text.trim();
                    if (!raw) return;
                    const lines = raw.split("\n");
                    const psLine = (lines[0] || "").trim().split(/\s+/);
                    const exePath = (lines[1] || "").trim();
                    const cwdPath = (lines[2] || "").trim();
                    if (psLine.length >= 10) {
                        root.inspectedProcess = {
                            pid: psLine[0],
                            ppid: psLine[1],
                            user: psLine[2],
                            state: psLine[3],
                            threads: psLine[4],
                            nice: psLine[5],
                            etime: psLine[6],
                            pmem: psLine[7],
                            vsz_mb: (Number(psLine[8] || 0) / 1024).toFixed(1),
                            exe: exePath || "—",
                            cwd: cwdPath || "—"
                        };
                    }
                } catch(e) {
                    console.log("[SystemMonitorService] Inspect error:", e);
                }
            }
        }
    }

    function inspectProcess(pid) {
        if (!pid) {
            root.inspectedProcess = ({});
            return;
        }
        const p = String(pid).replace(/[^0-9]/g, "");
        if (!p) return;
        root.inspectedProcess = ({ pid: p, loading: true });
        inspectProc.running = false;
        inspectProc.command = [
            "sh", "-c",
            `ps -p ${p} -o pid=,ppid=,user=,stat=,nlwp=,nice=,etime=,pmem=,vsz= 2>/dev/null | head -n1; readlink -f /proc/${p}/exe 2>/dev/null || echo "-"; readlink -f /proc/${p}/cwd 2>/dev/null || echo "-"`
        ];
        inspectProc.running = true;
    }

    // ── Manual Refresh ───────────────────────────────────────────────────────
    function refresh() {
        if (!dataProc.running) {
            root.loading = true;
            dataProc.running = true;
            if (!netProc.running) netProc.running = true;
        }
    }

    function _fmtRate(bytesPerSec) {
        if (bytesPerSec >= 1024 * 1024) return (bytesPerSec / (1024 * 1024)).toFixed(1) + " MB/s";
        if (bytesPerSec >= 1024) return (bytesPerSec / 1024).toFixed(1) + " KB/s";
        return Math.round(bytesPerSec) + " B/s";
    }

    function _fmtBytes(bytes) {
        if (bytes >= 1024 * 1024 * 1024) return (bytes / (1024 * 1024 * 1024)).toFixed(2) + " GB";
        return (bytes / (1024 * 1024)).toFixed(1) + " MB";
    }

    Process {
        id: netProc
        running: false
        command: [
            "python3", "-c",
            "import json, subprocess, time\n" +
            "iface, ip = '--', '--'\n" +
            "rt = subprocess.run(['ip', '-4', 'route', 'show', 'default'], capture_output=True, text=True).stdout.splitlines()\n" +
            "for l in rt:\n" +
            "    p = l.split()\n" +
            "    if 'dev' in p: iface = p[p.index('dev')+1]; break\n" +
            "if iface != '--':\n" +
            "    ad = subprocess.run(['ip', '-4', 'addr', 'show', iface], capture_output=True, text=True).stdout\n" +
            "    for l in ad.splitlines():\n" +
            "        if 'inet ' in l: ip = l.strip().split()[1].split('/')[0]; break\n" +
            "rx, tx = 0, 0\n" +
            "with open('/proc/net/dev') as f:\n" +
            "    for l in f.readlines()[2:]:\n" +
            "        k, v = l.split(':', 1)\n" +
            "        k = k.strip()\n" +
            "        if k == 'lo': continue\n" +
            "        if iface == '--' or k == iface:\n" +
            "            cols = v.split()\n" +
            "            rx += int(cols[0]); tx += int(cols[8])\n" +
            "print(json.dumps({'iface': iface, 'ip': ip, 'rx': rx, 'tx': tx, 'ts': time.time()}))"
        ]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const d = JSON.parse(text.trim());
                    let downBps = 0;
                    let upBps = 0;
                    if (root._prevNet && d.ts > root._prevNet.ts) {
                        const dt = d.ts - root._prevNet.ts;
                        downBps = Math.max(0, (d.rx - root._prevNet.rx) / dt);
                        upBps = Math.max(0, (d.tx - root._prevNet.tx) / dt);
                    }
                    root._prevNet = d;
                    const totalKbps = (downBps + upBps) / 1024.0;
                    const norm = Math.min(100, Math.round(Math.log10(1 + totalKbps) * 28));
                    const nextHist = root.netHistory.slice(-(root.maxHistory - 1));
                    nextHist.push(norm);
                    root.netHistory = nextHist;
                    root.net = {
                        iface: d.iface || "--",
                        ip: d.ip || "--",
                        down_str: root._fmtRate(downBps),
                        up_str: root._fmtRate(upBps),
                        rx_total: root._fmtBytes(d.rx || 0),
                        tx_total: root._fmtBytes(d.tx || 0),
                        rx_kb: Math.round(downBps / 1024),
                        tx_kb: Math.round(upBps / 1024)
                    };
                } catch(e) {}
            }
        }
    }

    // ── Auto Refresh Timer when panel is open ────────────────────────────────
    Timer {
        id: autoRefreshTimer
        interval: ShellState.liteMode ? 6000 : 3500
        repeat: true
        running: ShellState.systemMonitorOpen
        triggeredOnStart: false
        onTriggered: {
            root.refresh();
        }
    }

    // Fetch immediately whenever the monitor is opened
    Connections {
        target: ShellState
        function onSystemMonitorOpenChanged() {
            if (ShellState.systemMonitorOpen) {
                root.refresh();
            }
        }
    }
}
