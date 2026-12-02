import QtQuick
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

    function networkGlyph() {
        if (pill.net.primaryKind === "tether") return "󰕓";
        if (pill.net.primaryKind === "eth") return "󰈀";
        return pill.wifiGlyph();
    }

    function networkLabel() {
        if (pill.net.primaryKind === "tether") return "USB";
        if (pill.net.primaryKind === "eth") return "Ethernet";
        return pill.wifi.connectedName;
    }

    function wifiGlyph() {
        if (!pill.wifi.available || !pill.wifi.enabled) return "󰖪";
        return "󰖩";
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

            Text {
                anchors.centerIn: parent
                text: pill.profiles.current === "power-saver" ? "󰌪" : "󰓅"
                color: Theme.accentText
                font.family: Theme.textFont
                font.pixelSize: 13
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

                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: "●"
                    color: Theme.hot
                    font.pixelSize: 8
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

                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: "󰚰"
                    color: Theme.accentText
                    font.family: Theme.textFont
                    font.pixelSize: 12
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

            Text {
                anchors.centerIn: parent
                text: pill.notifications && pill.notifications.dnd
                    ? "󰂛" : "󰂚"
                color: pill.notifications && pill.notifications.dnd
                    ? Theme.textMuted
                    : (bellMouse.containsMouse ? Theme.textPrimary : Theme.textMuted)
                font.family: Theme.textFont
                font.pixelSize: Theme.pixelSize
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

                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: pill.networkGlyph()
                    color: wifiMouse.containsMouse ? Theme.textPrimary : Theme.textMuted
                    font.family: Theme.textFont
                    font.pixelSize: Theme.pixelSize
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

            Text {
                anchors.centerIn: parent
                text: "󰂯"
                color: btMouse.containsMouse ? Theme.textPrimary : Theme.textMuted
                font.family: Theme.textFont
                font.pixelSize: Theme.pixelSize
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

                Text {
                    text: pill.battery.glyph
                    color: pill.battery.charging ? Theme.accent : Theme.textMuted
                    font.family: Theme.textFont
                    font.pixelSize: Theme.pixelSize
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

            Text {
                anchors.centerIn: parent
                text: "󰐥"
                color: Theme.textPrimary
                font.family: Theme.textFont
                font.pixelSize: Theme.pixelSize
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
