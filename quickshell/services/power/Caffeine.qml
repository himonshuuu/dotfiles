import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland

// Keeps the session awake while enabled. The inhibitor is attached to a 1x1
// background layer surface, so it only exists while caffeinated.
Item {
    id: root
    visible: false

    property bool active: prefs.active

    PersistentProperties {
        id: prefs
        reloadableId: "caffeine"
        property bool active: false
    }

    function setActive(value) { prefs.active = value; }
    function toggle() { prefs.active = !prefs.active; }

    IpcHandler {
        target: "caffeine"
        function toggle(): void { root.toggle() }
        function on(): void { root.setActive(true) }
        function off(): void { root.setActive(false) }
        function info(): string {
            return JSON.stringify({ active: root.active });
        }
    }

    PanelWindow {
        id: inhibitWindow

        anchors { top: true; left: true }
        implicitWidth: 1
        implicitHeight: 1
        color: "transparent"
        visible: root.active

        WlrLayershell.layer: WlrLayer.Background
        WlrLayershell.namespace: "caffeine"
        WlrLayershell.exclusiveZone: -1
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

        IdleInhibitor {
            window: inhibitWindow
            enabled: root.active
        }
    }
}
