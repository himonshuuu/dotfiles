import QtQuick
import Quickshell
import Quickshell.Io

// Backlight brightness read from sysfs. sysfs has no inotify, so the file is
// polled. `changed` only fires on a real move - never for the first read.
Item {
    id: root

    property int percentage: -1
    property int pending: -1
    property real holdUntil: 0

    signal changed(int pct)

    // Slider writes are coalesced so a drag doesn't spawn one process per pixel.
    // The value is mirrored locally first, so the UI never snaps back while
    // brightnessctl is still landing.
    function setPercentage(pct) {
        const next = Math.max(1, Math.min(100, Math.round(pct)));
        root.percentage = next;
        root.pending = next;
        root.holdUntil = Date.now() + 250;
        if (!applyTimer.running) applyTimer.start();
    }

    Timer {
        id: applyTimer
        interval: 30
        onTriggered: {
            if (root.pending < 0) return;
            Quickshell.execDetached(["brightnessctl", "-q", "set", root.pending + "%"]);
            root.pending = -1;
        }
    }

    FileView {
        id: cur
        path: "/sys/class/backlight/amdgpu_bl1/brightness"
        preload: true
        printErrors: false
        onTextChanged: root.tick()
    }
    FileView {
        id: max
        path: "/sys/class/backlight/amdgpu_bl1/max_brightness"
        preload: true
        printErrors: false
        onTextChanged: root.tick()
    }

    function tick() {
        // A poll can land between coalesced writes; keep the optimistic value
        // instead of snapping the slider back for one frame.
        if (Date.now() < root.holdUntil) return;

        const b = parseInt(cur.text());
        const m = parseInt(max.text());
        if (!isFinite(b) || !isFinite(m) || m <= 0) return;

        const pct = Math.round(Math.max(0, Math.min(1, b / m)) * 100);
        if (pct === root.percentage) return;

        const first = root.percentage < 0;      // initial read, don't announce it
        root.percentage = pct;
        if (!first) root.changed(pct);
    }

    Timer {
        interval: 400
        running: true
        repeat: true
        onTriggered: cur.reload()
    }
}
