import QtQuick
import Quickshell
import Quickshell.Io

// Full-screen recording through wf-recorder. SIGINT finalises the file; the
// bar shows a red dot and elapsed time while it runs.
Item {
    id: root
    visible: false

    property bool available: false
    property bool recording: false
    property int seconds: 0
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
        // Video only: -a is intentionally not used.
        command: ["sh", "-c",
            "mkdir -p \"$HOME/Videos\"; exec wf-recorder -f " +
            "\"$HOME/Videos/rec-$(date +%Y%m%d-%H%M%S).mp4\""]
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

    function start() {
        if (!root.available || root.recording) return;
        root.seconds = 0;
        root.recording = true;
        rec.running = true;
    }

    function stop() {
        if (!root.recording) return;
        rec.signal(2);   // SIGINT finalises the recording
    }

    function toggle() {
        root.recording ? root.stop() : root.start();
    }

    IpcHandler {
        target: "recorder"
        function toggle(): void { root.toggle() }
        function start(): void { root.start() }
        function stop(): void { root.stop() }
        function info(): string {
            return JSON.stringify({
                available: root.available,
                recording: root.recording,
                seconds: root.seconds
            });
        }
    }
}
