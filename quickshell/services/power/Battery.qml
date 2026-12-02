import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.UPower

// Laptop battery state straight from UPower, plus the nerd-font glyph the bar
// shows next to the percentage. One step per 10%.
Item {
    id: root

    property var device: UPower.displayDevice

    readonly property bool ready: device ? (device.ready && device.isLaptopBattery) : false
    readonly property real raw: ready ? device.percentage : -1
    readonly property int percentage: (raw < 0) ? 0 : Math.round(raw * 100)

    readonly property bool charging: ready && (device.state === UPowerDeviceState.Charging
                                             || device.state === UPowerDeviceState.PendingCharge)
    readonly property bool full: ready && device.state === UPowerDeviceState.FullyCharged

    property int sysHealth: -1

    readonly property int health: (ready && device.healthSupported)
        ? Math.round(device.healthPercentage) : root.sysHealth

    readonly property string timeText: {
        if (!ready) return "";
        const seconds = charging ? device.timeToFull : device.timeToEmpty;
        if (!(seconds > 0)) return charging ? "Charging" : "";
        const minutes = Math.round(seconds / 60);
        const hours = Math.floor(minutes / 60);
        const rest = minutes % 60;
        return (hours > 0 ? hours + "h " : "") + rest + "m "
            + (charging ? "to full" : "left");
    }

    property int chargeLimit: -1

    FileView {
        id: fullFile
        path: "/sys/class/power_supply/BAT0/charge_full"
        preload: true
        printErrors: false
        onTextChanged: root.recalcHealth()
    }

    FileView {
        id: designFile
        path: "/sys/class/power_supply/BAT0/charge_full_design"
        preload: true
        printErrors: false
        onTextChanged: root.recalcHealth()
    }

    function recalcHealth() {
        const full = parseFloat(fullFile.text());
        const design = parseFloat(designFile.text());
        if (isFinite(full) && isFinite(design) && design > 0)
            root.sysHealth = Math.round(full / design * 100);
    }

    FileView {
        id: limitFile
        path: "/sys/class/power_supply/BAT0/charge_control_end_threshold"
        preload: true
        printErrors: false
        onTextChanged: {
            const value = parseInt(text());
            if (isFinite(value)) root.chargeLimit = value;
        }
    }

    Timer {
        interval: 10000
        running: true
        repeat: true
        onTriggered: limitFile.reload()
    }

    function setChargeLimit(value) {
        const limit = Math.max(50, Math.min(100, Math.round(value)));
        root.chargeLimit = limit;
        Quickshell.execDetached(["pkexec", "sh", "-c",
            "printf '%s' " + limit
            + " > /sys/class/power_supply/BAT0/charge_control_end_threshold"]);
    }

    readonly property string glyph: {
        if (!ready) return ""
        if (charging) return "󰂄"              // charging
        const p = percentage
        if (p >= 100) return "󰁹"               // full
        if (p >= 90) return "󰂂"
        if (p >= 80) return "󰂁"
        if (p >= 70) return "󰂀"
        if (p >= 60) return "󰁿"
        if (p >= 50) return "󰁾"
        if (p >= 40) return "󰁽"
        if (p >= 30) return "󰁼"
        if (p >= 20) return "󰁻"
        if (p >= 10) return "󰁺"
        return "󰂃"                                  // below 10
    }

    IpcHandler {
        target: "battery"
        function info(): string {
            return JSON.stringify({
                percentage: root.percentage,
                health: root.health,
                time: root.timeText,
                limit: root.chargeLimit,
                charging: root.charging
            });
        }
        function setLimit(value: int): void { root.setChargeLimit(value) }
    }
}
