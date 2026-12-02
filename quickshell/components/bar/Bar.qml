import QtQuick
import Quickshell
import Quickshell.Wayland
import "../../config/theme.js" as Theme

// One continuous GNOME-style panel: taskbar on the left, clock and player in
// the centre, status area on the right. The taskbar is unchanged; it simply
// lives inside the panel instead of floating on its own island.
PanelWindow {
    id: win

    anchors { top: true; left: true; right: true }
    implicitHeight: 36
    color: Theme.bg

    WlrLayershell.layer: WlrLayer.Top
    WlrLayershell.exclusiveZone: 36
    WlrLayershell.namespace: "gnome-bar"

    // required so they are set before any binding below is evaluated
    required property var apps      // services/apps/Running.qml
    required property var media     // services/media/Player.qml
    required property var battery   // services/power/Battery.qml
    required property var bluetooth // services/bluetooth/Bluetooth.qml
    required property var wifi      // services/network/Wifi.qml
    required property var net       // services/network/Network.qml
    required property var notifications // services/notifications/NotificationCenter.qml
    required property var updates   // services/power/Updates.qml
    required property var profiles  // services/power/Profiles.qml
    required property var recorder  // services/screenshot/Recorder.qml
    required property var activity  // services/activity/Activity.qml
    property var toggleNotif: function() {}
    property var openPowerMenu: function() {}
    property var openQuickSettings: function() {}
    property var toggleCalendar: function() {}

    // The hairline is the only edge the panel needs.
    Rectangle {
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        height: 1
        color: Theme.border
    }

    Taskbar {
        id: taskbar
        anchors.left: parent.left
        anchors.verticalCenter: parent.verticalCenter
        anchors.leftMargin: 12
        apps: win.apps
    }

    Tray {
        id: tray
        window: win
        anchors.right: controls.left
        anchors.rightMargin: 10
        anchors.verticalCenter: parent.verticalCenter
    }

    Indicators {
        id: indicators
        anchors.right: tray.left
        anchors.rightMargin: 10
        anchors.verticalCenter: parent.verticalCenter
        activity: win.activity
    }

    Speed {
        anchors.right: indicators.left
        anchors.rightMargin: 10
        anchors.verticalCenter: parent.verticalCenter
        net: win.net
    }

    Center {
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.verticalCenter: parent.verticalCenter
        media: win.media
        openCalendar: win.toggleCalendar
    }

    Controls {
        id: controls
        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter
        anchors.rightMargin: 12
        battery: win.battery
        bluetooth: win.bluetooth
        wifi: win.wifi
        net: win.net
        notifications: win.notifications
        updates: win.updates
        profiles: win.profiles
        recorder: win.recorder
        toggleNotif: win.toggleNotif
        openPowerMenu: win.openPowerMenu
        openQuickSettings: win.openQuickSettings
    }
}
