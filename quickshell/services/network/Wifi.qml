import QtQuick
import Quickshell.Io

// Wi-Fi through iwd's D-Bus API. Quickshell has no generic D-Bus QML type, so
// scripts/iwd_bridge.py keeps the bus connection and prints one JSON snapshot
// per second; this service turns that into plain QML properties.
Item {
    id: root
    visible: false

    property bool available: false
    property bool enabled: false
    property bool scanning: false
    property string state: "disconnected"
    property string connectedName: ""
    property real signal: 0
    property var networks: []

    property bool active: false        // detail list is on screen
    property string pendingName: ""
    property string lastError: ""
    property string fingerprint: ""

    readonly property bool connected: root.connectedName !== ""

    readonly property string bridgePath: Qt.resolvedUrl(
        "../../scripts/iwd_bridge.py").toString().replace("file://", "")

    Process {
        id: bridge
        command: ["python3", root.bridgePath]
        running: true
        stdinEnabled: true
        stdout: SplitParser {
            onRead: function(line) { root.handleLine(line) }
        }
        stderr: SplitParser {
            onRead: function(line) { console.warn("iwd_bridge:", line) }
        }
        onExited: function(exitCode) {
            console.warn("iwd_bridge exited:", exitCode);
            root.available = false;
            root.enabled = false;
            restartTimer.restart();
        }
    }

    Timer {
        id: restartTimer
        interval: 3000
        repeat: false
        onTriggered: bridge.running = true
    }

    // Keep the visible list fresh while the panel is open. iwd rate-limits
    // scans on its own, so a relaxed interval is enough.
    Timer {
        interval: 15000
        repeat: true
        running: root.active && root.enabled
        onTriggered: root.scan()
    }

    onActiveChanged: {
        if (root.active && root.enabled) root.scan();
    }

    onEnabledChanged: {
        if (root.active && root.enabled) root.scan();
    }

    // ------------------------------------------------------------- commands
    function send(command) {
        if (bridge.running) bridge.write(JSON.stringify(command) + "\n");
    }

    function toggle() {
        if (root.available) root.setEnabled(!root.enabled);
    }

    function setEnabled(value) {
        root.send({ cmd: value ? "enable" : "disable" });
    }

    function setActive(value) {
        root.active = value;
    }

    function scan() {
        if (root.available && root.enabled) root.send({ cmd: "scan" });
    }

    function clearError() {
        root.lastError = "";
        if (bridge.running) bridge.write("{\"cmd\":\"clear-error\"}\n");
    }

    function connectNetwork(network, psk) {
        if (!network) return;
        root.lastError = "";
        root.send({
            cmd: "connect",
            name: String(network.name),
            psk: psk === undefined || psk === null ? "" : String(psk)
        });
    }

    function disconnectNetwork(network) {
        if (!network || !network.connected) return;
        root.lastError = "";
        root.send({ cmd: "disconnect" });
    }

    function forgetNetwork(network) {
        if (!network) return;
        if (network.known || network.connected) {
            root.lastError = "";
            root.send({ cmd: "forget", name: String(network.name) });
        }
    }

    // -------------------------------------------------------------- bridge
    function bucket(strength) {
        return Math.max(0, Math.min(4, Math.floor((strength || 0) * 4)));
    }

    function handleLine(line) {
        var msg;
        try {
            msg = JSON.parse(line);
        } catch (error) {
            return;
        }
        if (!msg || msg.type !== "state") return;

        root.available = msg.available === true;
        root.enabled = msg.enabled === true;
        root.scanning = msg.scanning === true;
        root.state = String(msg.state || "disconnected");
        root.connectedName = String(msg.connected || "");
        root.signal = Number(msg.signal || 0);
        root.pendingName = String(msg.pending || "");
        root.lastError = String(msg.error || "");

        const next = msg.networks || [];
        var fp = root.enabled + "\n";
        for (var i = 0; i < next.length; i++) {
            const n = next[i];
            fp += String(n.name) + "|" + n.known + "|" + n.connected
                + "|" + n.type + "|" + root.bucket(n.signalStrength) + "\n";
        }
        if (fp !== root.fingerprint) {
            root.fingerprint = fp;
            root.networks = next;
        }
    }
}
