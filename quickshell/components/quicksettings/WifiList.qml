import QtQuick
import QtQuick.Layouts
import "../../config/theme.js" as Theme

// Wi-Fi detail list inside the quick-settings card. Left-click connects or
// disconnects, right-click forgets, and a new secure network expands an inline
// password field instead of opening a second window.
ColumnLayout {
    id: root

    property var wifi
    property bool active: false
    property var promptNet: null
    property var attemptedNet: null
    property string notice: ""

    signal promptClosed()

    spacing: 8

    onActiveChanged: {
        if (!root.active) root.cancelPrompt();
    }

    function barsFor(strength) {
        if (strength >= 0.75) return 4;
        if (strength >= 0.50) return 3;
        if (strength >= 0.25) return 2;
        if (strength > 0) return 1;
        return 0;
    }

    function statusOf(net) {
        if (!net) return "";
        if (root.wifi.pendingName === net.name) return "Connecting";
        if (net.connected)
            return "Connected  ·  " + Math.round(net.signalStrength * 100) + "%";
        if (net.known) return "Saved";
        return net.secured ? "Secured" : "Open";
    }

    function beginPrompt(net) {
        root.notice = "";
        root.wifi.clearError();
        root.promptNet = net;
        Qt.callLater(function() {
            pskInput.text = "";
            pskInput.forceActiveFocus();
        });
    }

    function cancelPrompt() {
        const wasOpen = root.promptNet !== null;
        root.promptNet = null;
        root.attemptedNet = null;
        root.notice = "";
        if (pskInput) pskInput.text = "";
        root.wifi.clearError();
        if (wasOpen) root.promptClosed();
    }

    function submit() {
        if (!root.promptNet) return;
        if (pskInput.text.length === 0) return;
        root.wifi.connectNetwork(root.promptNet, pskInput.text);
    }

    function action(net) {
        if (!net || root.wifi.pendingName !== "") return;
        root.notice = "";
        root.wifi.clearError();

        if (net.connected) {
            root.cancelPrompt();
            root.wifi.disconnectNetwork(net);
            return;
        }
        if (net.known) {
            root.cancelPrompt();
            root.attemptedNet = net;
            root.wifi.connectNetwork(net);
            return;
        }
        if (net.psk) {
            root.beginPrompt(net);
            return;
        }
        if (net.secured) {
            root.notice = "This network needs manual setup";
            return;
        }
        root.cancelPrompt();
        root.wifi.connectNetwork(net);
    }

    // ------------------------------------------------------------- heading
    RowLayout {
        Layout.fillWidth: true
        spacing: 8

        Text {
            Layout.fillWidth: true
            text: "Networks"
            color: Theme.textPrimary
            font.family: Theme.textFont
            font.pixelSize: 12
            font.weight: Font.Medium
        }

        Rectangle {
            visible: root.wifi.enabled && root.wifi.available
            width: 56
            height: 24
            radius: 6
            color: scanMouse.containsMouse ? Theme.bgItemHover : Theme.bgItem

            Text {
                anchors.centerIn: parent
                text: root.wifi.scanning ? "Scanning" : "Scan"
                color: Theme.textSecondary
                font.family: Theme.textFont
                font.pixelSize: 10
            }

            MouseArea {
                id: scanMouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: root.wifi.scan()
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
        visible: !root.wifi.available
        text: "No Wi-Fi adapter"
        color: Theme.textSecondary
        font.family: Theme.textFont
        font.pixelSize: 11
    }

    Text {
        Layout.fillWidth: true
        visible: root.wifi.available && !root.wifi.enabled
        text: "Wi-Fi is off"
        color: Theme.textSecondary
        font.family: Theme.textFont
        font.pixelSize: 11
    }

    Text {
        Layout.fillWidth: true
        visible: root.wifi.available && root.wifi.enabled
            && root.wifi.networks.length === 0
        text: root.wifi.scanning ? "Scanning" : "No networks found"
        color: Theme.textSecondary
        font.family: Theme.textFont
        font.pixelSize: 11
    }

    ListView {
        id: list
        Layout.fillWidth: true
        Layout.preferredHeight: Math.min(contentHeight, 224)
        visible: root.wifi.enabled && root.wifi.networks.length > 0
        model: root.wifi.networks
        spacing: 2
        clip: true
        boundsBehavior: Flickable.StopAtBounds

        delegate: Rectangle {
            id: row
            required property var modelData

            readonly property var net: modelData || null
            readonly property bool connected: net ? net.connected : false
            readonly property bool busy: net
                ? root.wifi.pendingName === net.name : false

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
                    id: signal
                    Layout.preferredWidth: 20
                    Layout.preferredHeight: 20

                    readonly property int bars: root.barsFor(
                        row.net ? row.net.signalStrength : 0)

                    Repeater {
                        model: 4

                        Rectangle {
                            required property int index
                            x: 3 + index * 4
                            anchors.bottom: parent.bottom
                            anchors.bottomMargin: 3
                            width: 2
                            height: 4 + index * 3
                            radius: 1
                            color: index < signal.bars
                                ? (row.connected ? Theme.accentText : Theme.textMuted)
                                : Theme.border
                        }
                    }
                }

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 2

                    Text {
                        Layout.fillWidth: true
                        text: row.net ? String(row.net.name) : ""
                        color: Theme.textPrimary
                        font.family: Theme.textFont
                        font.pixelSize: 12
                        elide: Text.ElideRight
                    }

                    Text {
                        Layout.fillWidth: true
                        text: root.statusOf(row.net)
                        color: row.busy
                            ? Theme.textSecondary
                            : (row.connected ? Theme.accentText : Theme.textMuted)
                        font.family: Theme.textFont
                        font.pixelSize: 10
                        elide: Text.ElideRight
                    }
                }

                Text {
                    visible: row.net && row.net.secured
                    text: "󰌾"
                    color: Theme.textMuted
                    font.family: Theme.textFont
                    font.pixelSize: 12
                }
            }

            MouseArea {
                anchors.fill: parent
                acceptedButtons: Qt.LeftButton | Qt.RightButton
                cursorShape: Qt.PointingHandCursor

                onClicked: function(mouse) {
                    if (!row.net) return;
                    if (mouse.button === Qt.RightButton) {
                        if (row.net.known || row.net.connected)
                            root.wifi.forgetNetwork(row.net);
                    } else {
                        root.action(row.net);
                    }
                }
            }
        }
    }

    // ------------------------------------------------------------- password
    Rectangle {
        Layout.fillWidth: true
        implicitHeight: promptCol.implicitHeight + 24
        visible: root.promptNet !== null
        radius: Theme.radiusControl
        color: Theme.bgItem
        border.width: 1
        border.color: Theme.border

        ColumnLayout {
            id: promptCol
            anchors.fill: parent
            anchors.margins: 12
            spacing: 8

            Text {
                Layout.fillWidth: true
                text: root.promptNet
                    ? ("Connect to " + String(root.promptNet.name)) : ""
                color: Theme.textPrimary
                font.family: Theme.textFont
                font.pixelSize: 11
                elide: Text.ElideRight
            }

            RowLayout {
                Layout.fillWidth: true
                spacing: 8

                Rectangle {
                    Layout.fillWidth: true
                    height: 32
                    radius: 6
                    color: Theme.bg
                    border.width: 1
                    border.color: pskInput.activeFocus ? Theme.accentText : Theme.border

                    Text {
                        anchors.left: parent.left
                        anchors.leftMargin: 10
                        anchors.right: parent.right
                        anchors.rightMargin: 10
                        anchors.verticalCenter: parent.verticalCenter
                        visible: pskInput.text.length === 0
                        text: "Password"
                        color: Theme.textMuted
                        font.family: Theme.textFont
                        font.pixelSize: 11
                    }

                    TextInput {
                        id: pskInput
                        anchors.fill: parent
                        anchors.leftMargin: 10
                        anchors.rightMargin: 10
                        verticalAlignment: TextInput.AlignVCenter
                        color: Theme.textPrimary
                        selectionColor: Theme.accent
                        selectedTextColor: Theme.textPrimary
                        font.family: Theme.textFont
                        font.pixelSize: 11
                        echoMode: TextInput.Password
                        selectByMouse: true
                        clip: true
                        onAccepted: root.submit()

                        Keys.onEscapePressed: function(event) {
                            root.cancelPrompt();
                            event.accepted = true;
                        }
                    }
                }

                Rectangle {
                    width: 76
                    height: 32
                    radius: 6
                    color: connectMouse.containsMouse ? Theme.activeBg : Theme.accent

                    Text {
                        anchors.centerIn: parent
                        text: "Connect"
                        color: Theme.textPrimary
                        font.family: Theme.textFont
                        font.pixelSize: 11
                    }

                    MouseArea {
                        id: connectMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.submit()
                    }
                }

                Rectangle {
                    width: 32
                    height: 32
                    radius: 6
                    color: cancelMouse.containsMouse ? Theme.bgItemHover : "transparent"

                    Text {
                        anchors.centerIn: parent
                        text: "✕"
                        color: Theme.textMuted
                        font.pixelSize: 11
                    }

                    MouseArea {
                        id: cancelMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.cancelPrompt()
                    }
                }
            }

            Text {
                Layout.fillWidth: true
                visible: root.wifi.lastError !== ""
                text: root.wifi.lastError
                color: Theme.hot
                font.family: Theme.textFont
                font.pixelSize: 10
                wrapMode: Text.Wrap
            }
        }

        onVisibleChanged: {
            if (visible) Qt.callLater(function() { pskInput.forceActiveFocus() });
        }
    }

    Text {
        Layout.fillWidth: true
        visible: root.promptNet === null
            && (root.notice !== "" || root.wifi.lastError !== "")
        text: root.notice !== "" ? root.notice : root.wifi.lastError
        color: Theme.hot
        font.family: Theme.textFont
        font.pixelSize: 10
        wrapMode: Text.Wrap
    }

    // iwd reports the station as connected before the WPA handshake is done,
    // so the prompt only closes once the bridge's Connect() call has actually
    // succeeded: pending clears, the SSID matches, and no error is set.
    function maybeClosePrompt() {
        if (root.promptNet !== null
            && root.wifi.pendingName === ""
            && root.wifi.lastError === ""
            && root.wifi.connectedName === String(root.promptNet.name))
            root.cancelPrompt();
    }

    Connections {
        target: root.wifi

        function onConnectedNameChanged() { root.maybeClosePrompt() }
        function onPendingNameChanged() { root.maybeClosePrompt() }

        function onLastErrorChanged() {
            // A saved network can lose its secret (router reset, password
            // changed). Fall back to the inline prompt instead of a dead end.
            if (root.promptNet === null && root.attemptedNet !== null
                && root.wifi.lastError === "This network needs a password")
                root.beginPrompt(root.attemptedNet);
        }
    }
}
