import QtQuick
import Quickshell
import "../../config/theme.js" as Theme

// Right island: status cells then the power button, every cell on the same 20px line.
Rectangle {
    id: pill

    implicitHeight: 30
    implicitWidth: row.implicitWidth + 20
    radius: Theme.radiusOuter
    color: Theme.bg

    required property var battery
    required property var bluetooth
    required property var wifi
    required property var net       // services/network/Network.qml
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
            width: pill.cell
            height: pill.cell

            Text {
                anchors.centerIn: parent
                text: "󰂚"
                color: bellMouse.containsMouse ? Theme.textPrimary : Theme.textMuted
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

            Image {
                anchors.centerIn: parent
                width: 14
                height: 14
                source: Quickshell.iconPath("bluetooth", true)
                asynchronous: true
                fillMode: Image.PreserveAspectFit
                opacity: btMouse.containsMouse ? 1.0 : 0.75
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
            width: 6
            height: pill.cell

            Text {
                anchors.centerIn: parent
                text: "•"
                color: Theme.textMuted
                font.family: Theme.textFont
                font.pixelSize: Theme.pixelSize
            }
        }

        Rectangle {
            width: pill.cell
            height: pill.cell
            radius: 6
            color: powerMouse.containsMouse ? Theme.activeBg : Theme.bgItem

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
