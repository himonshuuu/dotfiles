import QtQuick
import "../common"
import "../../config/theme.js" as Theme

// Right status section: status cells then the power button, every cell on the same 20px line.
Rectangle {
    id: pill

    implicitHeight: 30
    implicitWidth: row.implicitWidth + 8
    color: "transparent"

    required property var battery
    required property var bluetooth
    required property var wifi
    required property var net       // services/network/Network.qml
    required property var notifications // services/notifications/NotificationCenter.qml
    required property var updates   // services/power/Updates.qml
    required property var profiles  // services/power/Profiles.qml
    required property var recorder  // services/screenshot/Recorder.qml
    property var toggleNotif: function() {}
    property var openPowerMenu: function() {}
    property var openQuickSettings: function() {}

    readonly property int cell: 20

    function networkIcon() {
        if (pill.net.primaryKind === "tether") return "usb";
        if (pill.net.primaryKind === "eth") return "ethernet";
        return wifiIcon();
    }

    function networkLabel() {
        if (pill.net.primaryKind === "tether") return "USB";
        if (pill.net.primaryKind === "eth") return "Ethernet";
        return pill.wifi.connectedName;
    }

    function wifiIcon() {
        return (!pill.wifi.available || !pill.wifi.enabled)
            ? "wifi-off" : "wifi";
    }

    function batteryIcon() {
        if (pill.battery.charging) return "battery-charging";
        const p = pill.battery.percentage;
        if (p <= 10) return "battery-alert";
        if (p <= 30) return "battery-low";
        if (p <= 60) return "battery-medium";
        if (p <= 85) return "battery-high";
        return "battery-full";
    }

    Row {
        id: row
        anchors.centerIn: parent
        spacing: 6

        Item {
            width: 20
            height: pill.cell
            visible: pill.profiles && pill.profiles.available
                && pill.profiles.current !== "balanced"

            Icon {
                anchors.centerIn: parent
                name: pill.profiles.current === "power-saver" ? "leaf" : "bolt"
                color: Theme.accentText
                size: 14
            }

            MouseArea {
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                onClicked: pill.openQuickSettings("")
            }
        }

        Item {
            width: recRow.implicitWidth
            height: pill.cell
            visible: pill.recorder && pill.recorder.recording

            Row {
                id: recRow
                anchors.centerIn: parent
                spacing: 4

                Rectangle {
                    anchors.verticalCenter: parent.verticalCenter
                    width: 6
                    height: 6
                    radius: 3
                    color: Theme.hot
                }

                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: pill.recorder ? pill.recorder.elapsed : ""
                    color: Theme.textSecondary
                    font.family: Theme.textFont
                    font.pixelSize: Theme.pixelSize
                }
            }

            MouseArea {
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                onClicked: if (pill.recorder) pill.recorder.stop()
            }
        }

        Item {
            width: updatesRow.implicitWidth
            height: pill.cell
            visible: pill.updates && pill.updates.count > 0

            Row {
                id: updatesRow
                anchors.centerIn: parent
                spacing: 4

                Icon {
                    anchors.verticalCenter: parent.verticalCenter
                    name: "download"
                    color: Theme.accentText
                    size: 13
                }

                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: pill.updates ? String(pill.updates.count) : ""
                    color: Theme.accentText
                    font.family: Theme.textFont
                    font.pixelSize: Theme.pixelSize
                }
            }

            MouseArea {
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                onClicked: pill.openQuickSettings("")
            }
        }

        Item {
            width: pill.cell
            height: pill.cell

            Icon {
                anchors.centerIn: parent
                name: pill.notifications && pill.notifications.dnd
                    ? "bell-off" : "bell"
                color: pill.notifications && pill.notifications.dnd
                    ? Theme.textMuted
                    : (bellMouse.containsMouse ? Theme.textPrimary : Theme.textMuted)
                size: 14
            }
            MouseArea {
                id: bellMouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: pill.toggleNotif()
            }
        }

        Item {
            width: wifiRow.implicitWidth
            height: pill.cell

            Row {
                id: wifiRow
                anchors.centerIn: parent
                spacing: 4

                Icon {
                    anchors.verticalCenter: parent.verticalCenter
                    name: pill.networkIcon()
                    color: wifiMouse.containsMouse ? Theme.textPrimary : Theme.textMuted
                    size: 14
                }
                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    visible: pill.networkLabel() !== ""
                    text: pill.networkLabel()
                    color: wifiMouse.containsMouse ? Theme.textPrimary : Theme.textMuted
                    font.family: Theme.textFont
                    font.pixelSize: Theme.pixelSize
                    elide: Text.ElideRight
                    width: Math.min(implicitWidth, 100)
                }
            }
            MouseArea {
                id: wifiMouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: pill.openQuickSettings("wifi")
            }
        }

        Item {
            width: pill.cell
            height: pill.cell

            Icon {
                anchors.centerIn: parent
                name: pill.bluetooth.powered ? "bluetooth" : "bluetooth-off"
                color: btMouse.containsMouse ? Theme.textPrimary : Theme.textMuted
                size: 14
            }

            MouseArea {
                id: btMouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: pill.openQuickSettings("bluetooth")
            }
        }

        Item {
            width: battRow.implicitWidth
            height: pill.cell
            visible: pill.battery.ready

            Row {
                id: battRow
                anchors.centerIn: parent
                spacing: 4

                Icon {
                    name: pill.batteryIcon()
                    color: pill.battery.charging ? Theme.accent : Theme.textMuted
                    size: 14
                }
                Text {
                    text: pill.battery.percentage + "%"
                    color: Theme.textPrimary
                    font.family: Theme.textFont
                    font.pixelSize: Theme.pixelSize
                }
            }
        }

        Item {
            width: 4
            height: pill.cell
        }

        Rectangle {
            width: pill.cell
            height: pill.cell
            radius: 6
            color: powerMouse.containsMouse ? Theme.activeBg : "transparent"

            Icon {
                anchors.centerIn: parent
                name: "power"
                color: Theme.textPrimary
                size: 14
            }
            MouseArea {
                id: powerMouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: pill.openPowerMenu()
            }
        }
    }
}
