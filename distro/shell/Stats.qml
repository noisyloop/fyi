pragma Singleton
// CPU, memory and network status for the bar, read every few seconds.
import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
    id: root

    property int cpu: 0          // percent busy since the last read
    property real memUsedGiB: 0
    property string network: "…"   // "cable", "HomeWiFi 72%", "offline", ...
    property bool networkOk: true

    property var lastCpu: null   // [busy, total] jiffies

    function parse(text) {
        const lines = text.split("\n");
        let memTotal = 0, memAvailable = 0;
        for (const line of lines) {
            const f = line.trim().split(/\s+/);
            if (f[0] === "cpu") {
                const v = f.slice(1).map(Number);
                const idle = v[3] + (v[4] || 0);
                const total = v.reduce((a, b) => a + b, 0);
                if (lastCpu && total > lastCpu[1]) {
                    const busy = (total - idle) - lastCpu[0];
                    cpu = Math.round(100 * busy / (total - lastCpu[1]));
                }
                lastCpu = [total - idle, total];
            } else if (f[0] === "MemTotal:") {
                memTotal = Number(f[1]);
            } else if (f[0] === "MemAvailable:") {
                memAvailable = Number(f[1]);
            }
        }
        memUsedGiB = (memTotal - memAvailable) / 1048576;
    }

    Process {
        id: read
        // The first line of /proc/stat and two lines of /proc/meminfo.
        command: ["sh", "-c",
            "head -n1 /proc/stat; grep -E '^(MemTotal|MemAvailable):' /proc/meminfo"]
        running: true
        stdout: StdioCollector {
            onStreamFinished: root.parse(text)
        }
    }

    // "ok" or "bad", a tab, and what to show.
    Process {
        id: readNetwork
        command: ["fyi-network", "status"]
        running: true
        stdout: StdioCollector {
            onStreamFinished: {
                const f = text.trim().split("\t");
                if (f.length < 2)
                    return;
                root.networkOk = f[0] === "ok";
                root.network = f[1];
            }
        }
    }

    Timer {
        interval: 5000
        running: true
        repeat: true
        onTriggered: if (!readNetwork.running) readNetwork.running = true
    }

    Timer {
        interval: 3000
        running: true
        repeat: true
        onTriggered: read.running = true
    }
}
