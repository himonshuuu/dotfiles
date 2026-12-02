import QtQuick
import QtQuick.Layouts
import Quickshell.Bluetooth
import "../../config/theme.js" as Theme

// Bluetooth detail list inside the quick-settings card. Discovery starts when
// the section opens and stops when it closes (Bluetooth.qml owns that).
ColumnLayout {
    id: root

    property var bt
    property bool active: false

    spacing: 8

    function statusOf(d) {
        if (!d) return "";
        if (d.pairing) return "Pairing";
        if (d.connected) {
            if (d.batteryAvailable)
                return "Connected  ·  " + Math.round(d.battery * 100) + "%";
            return "Connected";
        }
        if (d.state === BluetoothDeviceState.Connecting) return "Connecting";
        if (d.state === BluetoothDeviceState.Disconnecting) return "Disconnecting";
        if (d.paired || d.bonded) return "Paired";
        return "Available";
    }

    // ------------------------------------------------------------- heading
    RowLayout {
        Layout.fillWidth: true
        spacing: 8

        Text {
            Layout.fillWidth: true
            text: "Devices"
            color: Theme.textPrimary
            font.family: Theme.textFont
            font.pixelSize: 12
            font.weight: Font.Medium
        }

        Rectangle {
            visible: root.bt.powered
            width: 56
            height: 28
            radius: 6
            color: scanMouse.containsMouse ? Theme.bgItemHover : Theme.bgItem

            Text {
                anchors.centerIn: parent
                text: root.bt.scanning ? "Stop" : "Scan"
                color: Theme.textSecondary
                font.family: Theme.textFont
                font.pixelSize: 10
            }

            MouseArea {
                id: scanMouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: root.bt.toggleScan()
            }
        }
    }

    Rectangle {
        Layout.fillWidth: true
        height: 1
        color: Theme.border
    }

    Text {
        Layout.fillWidth: true
        visible: !root.bt.powered
        text: "Bluetooth is off"
        color: Theme.textSecondary
        font.family: Theme.textFont
        font.pixelSize: 11
    }

    Text {
        Layout.fillWidth: true
        visible: root.bt.powered && root.bt.list.length === 0
        text: root.bt.scanning ? "Scanning" : "No devices found"
        color: Theme.textSecondary
        font.family: Theme.textFont
        font.pixelSize: 11
    }

    ListView {
        id: list
        Layout.fillWidth: true
        Layout.preferredHeight: Math.min(contentHeight, 224)
        visible: root.bt.powered && root.bt.list.length > 0
        model: root.bt.list
        spacing: 2
        clip: true
        boundsBehavior: Flickable.StopAtBounds

        delegate: Rectangle {
            id: row
            required property var modelData

            readonly property var dev: modelData || null
            readonly property bool connected: dev ? dev.connected : false

            width: list.width
            height: 44
            radius: Theme.radiusControl
            color: row.connected
                ? (rowHover.hovered ? Theme.bgItemHover : Theme.bgItem)
                : (rowHover.hovered ? Theme.bgItemHover : "transparent")

            HoverHandler { id: rowHover }

            Rectangle {
                anchors.left: parent.left
                anchors.verticalCenter: parent.verticalCenter
                visible: row.connected
                width: 2
                height: 20
                radius: 1
                color: Theme.accent
            }

            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: 12
                anchors.rightMargin: 12
                anchors.topMargin: 8
                anchors.bottomMargin: 8
                spacing: 10

                Item {
                    Layout.preferredWidth: 20
                    Layout.preferredHeight: 20

                    Text {
                        anchors.centerIn: parent
                        text: "󰂯"
                        color: row.connected ? Theme.accentText : Theme.textMuted
                        font.family: Theme.textFont
                        font.pixelSize: 16
                    }
                }

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 2

                    Text {
                        Layout.fillWidth: true
                        text: row.dev
                            ? String(row.dev.deviceName || row.dev.name || "Unknown device")
                            : ""
                        color: Theme.textPrimary
                        font.family: Theme.textFont
                        font.pixelSize: 12
                        elide: Text.ElideRight
                    }

                    Text {
                        Layout.fillWidth: true
                        text: root.statusOf(row.dev)
                        color: row.connected ? Theme.accentText : Theme.textMuted
                        font.family: Theme.textFont
                        font.pixelSize: 10
                        elide: Text.ElideRight
                    }
                }
            }

            MouseArea {
                anchors.fill: parent
                acceptedButtons: Qt.LeftButton | Qt.RightButton
                cursorShape: Qt.PointingHandCursor

                onClicked: function(mouse) {
                    if (!row.dev || row.dev.pairing) return;
                    if (mouse.button === Qt.RightButton) root.bt.forget(row.dev);
                    else root.bt.action(row.dev);
                }
            }
        }
    }
}
