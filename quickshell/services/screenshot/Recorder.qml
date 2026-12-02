import QtQuick
import Quickshell
import Quickshell.Io

// Video-only recording through wf-recorder. `toggle()` opens the same region
// picker as screenshots; `start()` records the whole screen. SIGINT finalises
// the file; the bar shows a red dot and elapsed time while it runs.
Item {
    id: root
    visible: false

    property bool available: false
    property bool recording: false
    property bool picking: false
    property int seconds: 0
    property string geometry: ""
    property string error: ""

    readonly property string elapsed: {
        const minutes = Math.floor(root.seconds / 60);
        const rest = root.seconds % 60;
        return minutes + ":" + (rest < 10 ? "0" : "") + rest;
    }

    Process {
        id: which
        command: ["sh", "-c", "command -v wf-recorder"]
        running: true
        stdout: StdioCollector {
            onStreamFinished: root.available = this.text.trim() !== ""
        }
    }

    Process {
        id: rec
        running: false
        onExited: function(exitCode) {
            if (!root.recording) return;
            root.recording = false;
            Quickshell.execDetached(["notify-send", "-i", "media-record",
                "Recording saved", "~/Videos/rec-*.mp4"]);
        }
    }

    Timer {
        interval: 1000
        running: root.recording
        repeat: true
        onTriggered: root.seconds++
    }

    function begin(geometry) {
        if (!root.available || root.recording) return;
        root.geometry = geometry || "";
        root.seconds = 0;
        root.recording = true;

        // Video only: -a is intentionally not used.
        const area = root.geometry
            ? "-g " + JSON.stringify(root.geometry) + " " : "";
        rec.command = ["sh", "-c",
            "mkdir -p \"$HOME/Videos\"; exec wf-recorder " + area
            + "-f \"$HOME/Videos/rec-$(date +%Y%m%d-%H%M%S).mp4\""];
        rec.running = true;
    }

    function start() { root.begin(""); }

    function openPicker() {
        if (!root.available || root.recording) return;
        root.picking = true;
    }

    function closePicker() { root.picking = false; }

    function captureRegion(x, y, w, h) {
        root.picking = false;
        if (w < 4 || h < 4) return;
        root.begin(Math.round(x) + "," + Math.round(y) + " "
            + Math.round(w) + "x" + Math.round(h));
    }

    function stop() {
        if (!root.recording) return;
        rec.signal(2);   // SIGINT finalises the recording
    }

    function toggle() {
        root.recording ? root.stop() : root.openPicker();
    }

    IpcHandler {
        target: "recorder"
        function toggle(): void { root.toggle() }
        function start(): void { root.start() }
        function region(): void { root.openPicker() }
        function cancel(): void { root.closePicker() }
        function stop(): void { root.stop() }
        function info(): string {
            return JSON.stringify({
                available: root.available,
                recording: root.recording,
                picking: root.picking,
                seconds: root.seconds,
                geometry: root.geometry
            });
        }
    }
}
