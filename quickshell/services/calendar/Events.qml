import QtQuick
import Quickshell.Io

// Calendar events from scripts/calendar_sync.py. The script stays read-only:
// it fetches the user's Google Calendar ICS feeds and emits JSON on stdout.
Item {
    id: root
    visible: false

    property var events: []
    property var byDay: ({})
    property bool loading: false
    property string error: ""
    property string updated: ""
    property real lastAttempt: 0

    readonly property string scriptPath: Qt.resolvedUrl(
        "../../scripts/calendar_sync.py").toString().replace("file://", "")

    Process {
        id: sync
        command: ["python3", root.scriptPath]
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
            if (exitCode !== 0 && root.error === "")
                root.error = "Calendar sync failed";
        }
    }

    Timer {
        interval: 15 * 60 * 1000
        repeat: true
        running: true
        onTriggered: root.refresh()
    }

    Component.onCompleted: Qt.callLater(root.refresh)

    function refresh() {
        if (sync.running) return;
        root.loading = true;
        root.lastAttempt = Date.now();
        root.error = "";
        sync.running = true;
    }

    function refreshIfStale(maxAge) {
        if (Date.now() - root.lastAttempt > (maxAge || 300000))
            root.refresh();
    }

    function parse(text) {
        if (!text || text.trim() === "") return;

        var data;
        try {
            data = JSON.parse(text);
        } catch (error) {
            root.error = "Could not read calendar data";
            return;
        }

        if (data.ok === false) {
            // Keep the last good events when a refresh fails.
            if (data.error) root.error = String(data.error);
            return;
        }

        root.events = data.events || [];
        root.byDay = root.group(root.events);
        root.updated = String(data.updated || "");
        root.error = (data.errors && data.errors.length > 0)
            ? String(data.errors[0]) : "";
    }

    function group(list) {
        const out = {};
        for (var i = 0; i < list.length; i++) {
            const event = list[i];
            if (!event.date) continue;
            (out[event.date] = out[event.date] || []).push(event);
        }
        return out;
    }
}
