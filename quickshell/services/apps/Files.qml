import QtQuick
import Quickshell
import Quickshell.Io

// Small file-search provider for the launcher. find is used because it is
// always present; the depth cap keeps it responsive.
Item {
    id: root
    visible: false

    property var results: []
    property string query: ""
    property string runningQuery: ""
    property bool searching: false

    function search(text) {
        root.query = String(text || "");
        if (root.query.trim().length < 2) {
            root.results = [];
            return;
        }
        debounce.restart();
    }

    function clear() {
        root.query = "";
        root.results = [];
    }

    Timer {
        id: debounce
        interval: 280
        onTriggered: root.run()
    }

    Process {
        id: find
        running: false
        stdout: StdioCollector {
            onStreamFinished: {
                if (root.runningQuery !== root.query
                    || root.query.trim().length < 2) return;
                const out = [];
                const lines = String(this.text).split("\n");
                for (var i = 0; i < lines.length; i++) {
                    const path = lines[i].trim();
                    if (path === "") continue;
                    out.push({
                        name: path.split("/").pop(),
                        path: path
                    });
                }
                root.results = out;
            }
        }
        onExited: {
            root.searching = false;
            if (root.runningQuery !== root.query) debounce.restart();
        }
    }

    function run() {
        if (find.running) return;
        root.searching = true;
        root.runningQuery = root.query;
        find.command = ["sh", "-c",
            "find \"$HOME\" -maxdepth 4 -type f -iname \"*$1*\" " +
            "-not -path \"*/.git/*\" -not -path \"*/node_modules/*\" " +
            "-not -path \"*/.cache/*\" 2>/dev/null | head -n 8",
            "qs-files", root.query];
        find.running = true;
    }

    IpcHandler {
        target: "files"
        function search(text: string): void { root.search(text) }
        function info(): string {
            return JSON.stringify({
                query: root.query,
                searching: root.searching,
                results: root.results.map(function(entry) {
                    return entry.path;
                })
            });
        }
    }
}
