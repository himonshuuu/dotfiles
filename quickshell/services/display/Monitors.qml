import QtQuick
import Quickshell
import Quickshell.Io

// Hyprland monitor controls: refresh rate, scale and a layout reset.
Item {
    id: root
    visible: false

    property var monitors: []
    property string fingerprint: ""
    property string error: ""

    Process {
        id: get
        command: ["hyprctl", "monitors", "-j"]
        running: false
        stdout: StdioCollector {
            onStreamFinished: root.parse(this.text)
        }
        onExited: function(code) {
            if (code !== 0) root.error = "Could not read monitors"
        }
    }

    Timer {
        interval: 5000
        running: true
        repeat: true
        onTriggered: root.refresh()
    }

    Component.onCompleted: Qt.callLater(root.refresh)

    function refresh() {
        if (get.running) return;
        root.error = "";
        get.running = true;
    }

    function parse(text) {
        try {
            const list = JSON.parse(text);
            const next = list.map(function(monitor) {
                return {
                    name: String(monitor.name || ""),
                    width: Number(monitor.width || 0),
                    height: Number(monitor.height || 0),
                    refreshRate: Number(monitor.refreshRate || 0),
                    scale: Number(monitor.scale || 1),
                    x: Number(monitor.x || 0),
                    y: Number(monitor.y || 0),
                    focused: monitor.focused === true,
                    availableModes: monitor.availableModes || []
                };
            });
            const fingerprint = JSON.stringify(next);
            if (fingerprint === root.fingerprint) return;
            root.fingerprint = fingerprint;
            root.monitors = next;
        } catch (error) {
            root.error = "Could not read monitors";
        }
    }

    function refreshRates(monitor) {
        const rates = [];
        const prefix = monitor.width + "x" + monitor.height + "@";
        for (var i = 0; i < monitor.availableModes.length; i++) {
            const mode = String(monitor.availableModes[i]);
            if (mode.indexOf(prefix) !== 0) continue;
            const match = mode.match(/@([\d.]+)Hz/);
            if (!match) continue;
            const value = Number(match[1]);
            if (rates.indexOf(value) < 0) rates.push(value);
        }
        rates.sort(function(a, b) { return a - b; });
        return rates;
    }

    function currentMode(monitor) {
        return monitor.width + "x" + monitor.height
            + "@" + Math.round(monitor.refreshRate);
    }

    function apply(monitor, mode, scale) {
        const rule = monitor.name + "," + mode + ","
            + monitor.x + "x" + monitor.y + "," + scale;
        Quickshell.execDetached(["hyprctl", "keyword", "monitor", rule]);
    }

    function cycleRefresh(monitor) {
        const rates = root.refreshRates(monitor);
        if (rates.length < 2) return;
        var index = 0;
        for (var i = 0; i < rates.length; i++)
            if (Math.abs(rates[i] - monitor.refreshRate) < 0.5) index = i;
        index = (index + 1) % rates.length;
        root.apply(monitor, monitor.width + "x" + monitor.height + "@"
            + rates[index], monitor.scale);
    }

    function cycleScale(monitor) {
        const scales = [1, 1.25, 1.5, 1.75, 2];
        var index = 0;
        var best = 1e9;
        for (var i = 0; i < scales.length; i++) {
            const distance = Math.abs(scales[i] - monitor.scale);
            if (distance < best) { best = distance; index = i; }
        }
        index = (index + 1) % scales.length;
        root.apply(monitor, root.currentMode(monitor), scales[index]);
    }

    function resetLayout(monitor) {
        Quickshell.execDetached(["hyprctl", "keyword", "monitor",
            monitor.name + ",preferred,auto,1"]);
    }

    function hz(monitor) {
        return Math.round(monitor.refreshRate) + " Hz";
    }

    function scaleText(monitor) {
        return (Math.round(monitor.scale * 100) / 100) + "x";
    }

    IpcHandler {
        target: "display"
        function refresh(): void { root.refresh() }
        function info(): string {
            return JSON.stringify(root.monitors.map(function(monitor) {
                return {
                    name: monitor.name,
                    mode: root.currentMode(monitor),
                    scale: monitor.scale
                };
            }));
        }
    }
}
