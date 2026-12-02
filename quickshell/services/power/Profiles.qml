import QtQuick
import Quickshell
import Quickshell.Io

// power-profiles-daemon control. Kept separate from battery state so the
// quick-settings row simply disappears when PPD is not installed.
Item {
    id: root
    visible: false

    property bool available: false
    property string current: ""
    property var profiles: []

    Process {
        id: which
        command: ["sh", "-c", "command -v powerprofilesctl"]
        running: true
        stdout: StdioCollector {
            onStreamFinished: {
                root.available = this.text.trim() !== "";
                if (root.available) {
                    list.running = true;
                    get.running = true;
                }
            }
        }
    }

    Process {
        id: list
        command: ["powerprofilesctl", "list"]
        running: false
        stdout: StdioCollector {
            onStreamFinished: {
                const names = [];
                const lines = String(this.text).split("\n");
                for (const line of lines) {
                    const match = line.match(
                        /^\s*\*?\s*(power-saver|balanced|performance):/);
                    if (match && names.indexOf(match[1]) < 0)
                        names.push(match[1]);
                }
                const order = ["power-saver", "balanced", "performance"];
                names.sort(function(a, b) {
                    return order.indexOf(a) - order.indexOf(b);
                });
                root.profiles = names.length > 0
                    ? names : order;
            }
        }
    }

    Process {
        id: get
        command: ["powerprofilesctl", "get"]
        running: false
        stdout: StdioCollector {
            onStreamFinished: {
                const value = this.text.trim();
                if (value !== "") root.current = value;
            }
        }
    }

    Process {
        id: setter
        running: false
    }

    Timer {
        interval: 10000
        running: root.available
        repeat: true
        onTriggered: if (!get.running) get.running = true
    }

    function setProfile(name) {
        if (!root.available || name === "") return;
        setter.command = ["powerprofilesctl", "set", name];
        setter.running = true;
        root.current = name;
    }

    function label(name) {
        if (name === "power-saver") return "Saver";
        if (name === "performance") return "Perf";
        return "Balanced";
    }

    IpcHandler {
        target: "powerprofile"
        function set(name: string): void { root.setProfile(name) }
        function info(): string {
            return JSON.stringify({
                available: root.available,
                current: root.current,
                profiles: root.profiles
            });
        }
    }
}
