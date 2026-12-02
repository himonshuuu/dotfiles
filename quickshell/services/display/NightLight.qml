import QtQuick
import Quickshell
import Quickshell.Io

// Blue-light filter through hyprsunset's hyprctl IPC. hyprsunset is started on
// demand if it is not already running.
Item {
    id: root
    visible: false

    property bool available: false
    property bool active: prefs.active
    property int temperature: prefs.temperature

    PersistentProperties {
        id: prefs
        reloadableId: "nightLight"
        property bool active: false
        property int temperature: 3500
    }

    Process {
        id: which
        command: ["sh", "-c", "command -v hyprsunset"]
        running: true
        stdout: StdioCollector {
            onStreamFinished: {
                root.available = this.text.trim() !== "";
                if (root.available) probe.running = true;
            }
        }
    }

    // Do not start a second daemon if the user already autostarted one.
    Process {
        id: probe
        command: ["hyprctl", "hyprsunset", "profile"]
        running: false
        onExited: function(exitCode) {
            if (exitCode !== 0) daemon.running = true;
            settle.restart();
        }
    }

    Process {
        id: daemon
        command: ["hyprsunset"]
        running: false
    }

    Timer {
        id: settle
        interval: 700
        onTriggered: if (prefs.active) root.apply()
    }

    Timer {
        id: applyTimer
        interval: 100
        onTriggered: root.apply()
    }

    function toggle() {
        if (!root.available) return;
        prefs.active = !prefs.active;
        applyTimer.restart();
    }

    function setActive(value) {
        if (value && !root.available) return;
        prefs.active = value;
        applyTimer.restart();
    }

    function setTemperature(value) {
        prefs.temperature = Math.max(2500,
            Math.min(6500, Math.round(value)));
        if (prefs.active) applyTimer.restart();
    }

    function apply() {
        if (!root.available) return;
        if (prefs.active) {
            Quickshell.execDetached(["hyprctl", "hyprsunset", "temperature",
                String(prefs.temperature)]);
        } else {
            Quickshell.execDetached(["hyprctl", "hyprsunset", "identity"]);
        }
    }

    IpcHandler {
        target: "nightlight"
        function toggle(): void { root.toggle() }
        function on(): void { root.setActive(true) }
        function off(): void { root.setActive(false) }
        function setTemp(kelvin: int): void { root.setTemperature(kelvin) }
        function info(): string {
            return JSON.stringify({
                available: root.available,
                active: root.active,
                temperature: root.temperature
            });
        }
    }
}
