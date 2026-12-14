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

    property var groups: []
    property var topByMem: []
    property var topByCpu: []
    property var topBySwap: []

    property var cpuHistory: []
    property var ramHistory: []
    property var swapHistory: []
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
