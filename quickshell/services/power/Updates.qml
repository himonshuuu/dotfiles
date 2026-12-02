import QtQuick
import Quickshell
import Quickshell.Io

// Pending Arch + AUR updates. paru -Qu is preferred because it also sees AUR
// packages; checkupdates / pacman -Qu are fallbacks for machines without paru.
Item {
    id: root
    visible: false

    property int count: 0
    property var packages: []
    property bool loading: false
    property string error: ""
    property real lastCheck: 0

    Process {
        id: check
        command: ["sh", "-c",
            "if command -v paru >/dev/null 2>&1; then paru -Qu; " +
            "elif command -v checkupdates >/dev/null 2>&1; then checkupdates; " +
            "else pacman -Qu; fi"]
        running: false

        stdout: StdioCollector {
            onStreamFinished: root.parse(this.text)
        }
        stderr: SplitParser {
            onRead: function(line) {
                if (line !== "") root.error = String(line);
            }
        }
        onExited: function(exitCode) {
            root.loading = false;
        }
    }

    Timer {
        interval: 6 * 60 * 60 * 1000
        running: true
        repeat: true
        onTriggered: root.refresh()
    }

    Component.onCompleted: Qt.callLater(root.refresh)

    function refresh() {
        if (check.running) return;
        root.loading = true;
        root.lastCheck = Date.now();
        root.error = "";
        check.running = true;
    }

    function refreshIfStale(maxAge) {
        if (Date.now() - root.lastCheck > (maxAge || 21600000))
            root.refresh();
    }

    function parse(text) {
        const lines = String(text).split("\n")
            .map(function(line) { return line.trim(); })
            .filter(function(line) { return line.indexOf(" -> ") >= 0; });
        root.packages = lines;
        root.count = lines.length;
    }

    function openUpdater() {
        Quickshell.execDetached(["kitty", "-e", "paru", "-Syu"]);
    }

    IpcHandler {
        target: "updates"
        function refresh(): void { root.refresh() }
        function open(): void { root.openUpdater() }
        function info(): string {
            return JSON.stringify({
                count: root.count,
                loading: root.loading,
                error: root.error
            });
        }
    }
}
