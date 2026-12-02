import QtQuick
import Quickshell
import Quickshell.Io

// cliphist owns the actual history; this service starts its watcher and
// exposes the list to the popup.
Item {
    id: root
    visible: false

    property bool available: false
    property var entries: []
    property bool loading: false
    property string error: ""

    Process {
        id: which
        command: ["sh", "-c", "command -v cliphist"]
        running: true
        stdout: StdioCollector {
            onStreamFinished: {
                root.available = this.text.trim() !== "";
                if (root.available) watch.running = true;
            }
        }
    }

    Process {
        id: watch
        command: ["wl-paste", "--watch", "cliphist", "store"]
        running: false
    }

    Process {
        id: list
        command: ["cliphist", "list"]
        running: false
        stdout: StdioCollector {
            onStreamFinished: root.parse(this.text)
        }
        onExited: function() { root.loading = false }
    }

    function refresh() {
        if (!root.available || list.running) return;
        root.loading = true;
        root.error = "";
        list.running = true;
    }

    function parse(text) {
        const out = [];
        const lines = String(text).split("\n");
        for (var i = 0; i < lines.length; i++) {
            const line = lines[i];
            if (line.trim() === "") continue;
            const tab = line.indexOf("\t");
            if (tab < 0) continue;
            const id = line.slice(0, tab).trim();
            const preview = line.slice(tab + 1).trim();
            const isImage = preview.indexOf("[[ binary data") === 0;
            const match = preview.match(
                /\b(png|jpe?g|gif|webp|bmp|tiff)\b/i);
            const extension = isImage
                ? (match ? match[1].replace("jpeg", "jpg") : "png") : "";
            out.push({
                id: id,
                preview: preview,
                image: isImage,
                path: "/tmp/qs-clipboard/" + id
                    + (extension !== "" ? "." + extension : "")
            });
        }
        root.entries = out;
    }

    function copy(entry) {
        if (!entry) return;
        Quickshell.execDetached(["sh", "-c",
            "cliphist decode \"$1\" | wl-copy", "qs-clip", String(entry.id)]);
    }
}
