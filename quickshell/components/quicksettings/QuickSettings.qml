import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import "../../config/theme.js" as Theme
import "../../utils/icons.js" as Icons

// Combined quick settings: Wi-Fi, Bluetooth, volume, brightness and the two
// session shortcuts, anchored to the bar exactly where the old Bluetooth card
// lived. One expanded section at a time keeps the popover short.
PanelWindow {
    id: win

    anchors { top: true; bottom: true; left: true; right: true }
    color: "transparent"
    visible: win.isOpen || card.opacity > 0

    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "quicksettings"
    WlrLayershell.exclusiveZone: -1
    WlrLayershell.keyboardFocus: win.isOpen ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

    required property var wifi
    required property var bt
    required property var volume
    required property var brightness
    required property var battery
    required property var center
    required property var notifications
    required property var caffeine
    required property var nightLight
    required property var profiles
    required property var updates
    required property var recorder
    required property var audio
    required property var monitors

    property var openNotifs: function() {}
    property var openPowerMenu: function() {}

    property bool isOpen: false
    property string expanded: ""

    signal opened()

    IpcHandler {
        target: "quicksettings"
        function toggle(): void { win.toggle() }
        function open(): void { win.open() }
        function hide(): void { win.close() }
        function wifi(): void { win.open("wifi") }
        function bluetooth(): void { win.open("bluetooth") }
        function notifications(): void { win.open("notifications") }
        function info(): void {
            console.log("quicksettings open=" + win.isOpen
                + " section=" + win.expanded
                + " wifi=" + win.wifi.connectedName
                + " bt=" + win.bt.connectedName);
        }
    }

    function open(section) {
        if (section !== undefined && section !== null && section !== "")
            win.expanded = section;
        win.isOpen = true;
        if (win.updates) win.updates.refreshIfStale(21600000);
        win.syncActive();
        win.opened();
        Qt.callLater(function() { keys.forceActiveFocus() });
    }

    function close() {
        win.isOpen = false;
        win.expanded = "";
        win.syncActive();
    }

    function toggle() { win.isOpen ? win.close() : win.open() }

    function toggleSection(section) {
        if (!win.isOpen) {
            win.open(section);
            return;
        }
        win.expanded = win.expanded === section ? "" : section;
        win.syncActive();
    }

    function syncActive() {
        win.wifi.setActive(win.isOpen && win.expanded === "wifi");
        win.bt.setActive(win.isOpen && win.expanded === "bluetooth");
    }

    onIsOpenChanged: {
        if (!win.isOpen) {
            win.expanded = "";
            win.syncActive();
        } else {
            win.syncActive();
            Qt.callLater(function() { keys.forceActiveFocus() });
        }
    }

    onExpandedChanged: win.syncActive()

    function wifiGlyph() {
        if (!win.wifi.available || !win.wifi.enabled) return "󰖪";
        return "󰖩";
    }

    function wifiDetail() {
        if (!win.wifi.available) return "Unavailable";
        if (!win.wifi.enabled) return "Off";
        return win.wifi.connectedName !== "" ? win.wifi.connectedName : "Disconnected";
    }

    function btGlyph() { return win.bt.powered ? "󰂯" : "󰂲" }

    function btDetail() {
        if (!win.bt.adapter) return "Unavailable";
        if (!win.bt.powered) return "Off";
        return win.bt.connectedName !== "" ? win.bt.connectedName : "Not connected";
    }

    function volumeGlyph() {
        if (win.volume.muted || win.volume.level <= 0) return "󰝟";
        if (win.volume.level > 0.66) return "󰕾";
        if (win.volume.level > 0.33) return "󰖀";
        return "󰕿";
    }

    // Quickshell.iconPath is only reachable from QML, so the shared
    // utils/icons.js resolver hands the lookup back through this function.
    function themed(name) { return Quickshell.iconPath(name, true); }

    function notificationTitle(n) {
        if (!n) return "";
        if (n.summary !== "") return n.summary;
        if (n.body !== "") return n.body;
        return "Notification";
    }

    // ----------------------------------------------------------------- keys
    Item {
        id: keys
        anchors.fill: parent
        focus: win.isOpen

        Keys.onPressed: function(event) {
            if (event.key === Qt.Key_Escape) {
                win.close();
                event.accepted = true;
            }
        }
    }

    // Click outside the card closes. Card chrome swallows its own clicks.
    MouseArea {
        anchors.fill: parent
        onClicked: win.close()
    }

    // ----------------------------------------------------------------- card
    Rectangle {
        id: card
        z: 1

        anchors.top: parent.top
        anchors.right: parent.right
        anchors.topMargin: 44
        anchors.rightMargin: 12
        width: 384
        height: Math.min(col.implicitHeight + 32, win.height - 80)
        radius: Theme.radiusOuter
        color: Theme.bg
        border.width: 1
        border.color: Theme.border
        opacity: win.isOpen ? 1 : 0
        clip: true

        Behavior on opacity { NumberAnimation { duration: 120; easing.type: Easing.OutCubic } }

        MouseArea {
            anchors.fill: parent
        }

        ColumnLayout {
            id: col
            anchors.fill: parent
            anchors.margins: 16
            spacing: 12

            // ----------------------------------------------------- heading
            RowLayout {
                Layout.fillWidth: true
                spacing: 8

                Text {
                    Layout.fillWidth: true
                    text: "Quick Settings"
                    color: Theme.textPrimary
                    font.family: Theme.textFont
                    font.pixelSize: 14
                    font.weight: Font.Medium
                }

                RowLayout {
                    visible: win.battery.ready
                    spacing: 6

                    Text {
                        text: win.battery.glyph
                        color: win.battery.charging ? Theme.accentText : Theme.textMuted
                        font.family: Theme.textFont
                        font.pixelSize: 14
                    }

                    Text {
                        text: win.battery.percentage + "%"
                        color: Theme.textSecondary
                        font.family: Theme.textFont
                        font.pixelSize: 10
                    }
                }
            }

            // ------------------------------------------------------ tiles
            RowLayout {
                Layout.fillWidth: true
                spacing: 8

                QsTile {
                    Layout.fillWidth: true
                    glyph: win.wifiGlyph()
                    label: "Wi-Fi"
                    detail: win.wifiDetail()
                    active: win.wifi.enabled && win.wifi.available
                    available: win.wifi.available
                    expanded: win.expanded === "wifi"
                    onToggled: win.wifi.toggle()
                    onExpandToggled: win.toggleSection("wifi")
                }

                QsTile {
                    Layout.fillWidth: true
                    glyph: win.btGlyph()
                    label: "Bluetooth"
                    detail: win.btDetail()
                    active: win.bt.powered
                    available: !!win.bt.adapter
                    expanded: win.expanded === "bluetooth"
                    onToggled: win.bt.setPowered(!win.bt.powered)
                    onExpandToggled: win.toggleSection("bluetooth")
                }
            }

            // ----------------------------------------------------- toggles
            RowLayout {
                Layout.fillWidth: true
                spacing: 8

                QsToggle {
                    Layout.fillWidth: true
                    glyph: win.notifications.dnd ? "󰂛" : "󰂚"
                    label: "DND"
                    active: win.notifications.dnd
                    onToggled: win.notifications.toggleDnd()
                }

                QsToggle {
                    Layout.fillWidth: true
                    glyph: "󰅶"
                    label: "Awake"
                    active: win.caffeine.active
                    onToggled: win.caffeine.toggle()
                }

                QsToggle {
                    Layout.fillWidth: true
                    glyph: "󰖔"
                    label: "Night"
                    active: win.nightLight.active
                    available: win.nightLight.available
                    onToggled: win.nightLight.toggle()
                }

                QsToggle {
                    Layout.fillWidth: true
                    glyph: "󰑊"
                    label: "Record"
                    active: win.recorder.recording
                    available: win.recorder.available
                    onToggled: win.recorder.toggle()
                }
            }

            RowLayout {
                Layout.fillWidth: true
                spacing: 6
                visible: win.profiles.available

                Text {
                    text: "Power"
                    color: Theme.textMuted
                    font.family: Theme.textFont
                    font.pixelSize: 9
                }

                Repeater {
                    model: win.profiles.profiles

                    Rectangle {
                        required property var modelData
                        Layout.fillWidth: true
                        height: 26
                        radius: 6
                        color: win.profiles.current === modelData
                            ? Theme.activeBg : Theme.bgItem

                        Text {
                            anchors.centerIn: parent
                            text: win.profiles.label(modelData)
                            color: win.profiles.current === modelData
                                ? Theme.textPrimary : Theme.textSecondary
                            font.family: Theme.textFont
                            font.pixelSize: 9
                        }

                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: win.profiles.setProfile(modelData)
                        }
                    }
                }
            }

            // ---------------------------------------------------- details
            WifiList {
                Layout.fillWidth: true
                visible: win.expanded === "wifi"
                wifi: win.wifi
                active: win.isOpen && win.expanded === "wifi"
                onPromptClosed: keys.forceActiveFocus()
            }

            BluetoothList {
                Layout.fillWidth: true
                visible: win.expanded === "bluetooth"
                bt: win.bt
                active: win.isOpen && win.expanded === "bluetooth"
            }

            Rectangle {
                Layout.fillWidth: true
                height: 1
                color: Theme.border
            }

            // ---------------------------------------------------- sliders
            RowLayout {
                Layout.fillWidth: true
                spacing: 12

                Rectangle {
                    width: 28
                    height: 28
                    radius: 6
                    color: muteMouse.containsMouse ? Theme.bgItemHover : "transparent"

                    Text {
                        anchors.centerIn: parent
                        text: win.volumeGlyph()
                        color: win.volume.muted ? Theme.textMuted : Theme.textSecondary
                        font.family: Theme.textFont
                        font.pixelSize: 16
                    }

                    MouseArea {
                        id: muteMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: win.volume.toggleMute()
                    }
                }

                QsSlider {
                    Layout.fillWidth: true
                    value: win.volume.level
                    fillColor: win.volume.muted ? Theme.textMuted : Theme.accent
                    onMoved: function(value) { win.volume.setLevel(value) }
                }

                Text {
                    Layout.preferredWidth: 44
                    horizontalAlignment: Text.AlignRight
                    text: win.volume.muted ? "Muted" : Math.round(win.volume.level * 100) + "%"
                    color: Theme.textSecondary
                    font.family: Theme.textFont
                    font.pixelSize: 10
                }
            }

            // ------------------------------------------------- audio route
            RowLayout {
                Layout.fillWidth: true
                spacing: 6
                visible: win.audio.sinks.length > 0

                Text {
                    text: "Out"
                    Layout.preferredWidth: 24
                    color: Theme.textMuted
                    font.family: Theme.textFont
                    font.pixelSize: 9
                }

                Rectangle {
                    width: 20
                    height: 20
                    radius: 5
                    color: outPrevHover.hovered ? Theme.bgItemHover : "transparent"

                    Text {
                        anchors.centerIn: parent
                        text: "‹"
                        color: Theme.textMuted
                        font.family: Theme.textFont
                        font.pixelSize: 14
                    }

                    HoverHandler { id: outPrevHover }
                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: win.audio.cycleSink(-1)
                    }
                }

                Text {
                    Layout.fillWidth: true
                    text: win.audio.sinkLabel
                    color: Theme.textSecondary
                    font.family: Theme.textFont
                    font.pixelSize: 10
                    elide: Text.ElideRight
                }

                Rectangle {
                    width: 20
                    height: 20
                    radius: 5
                    color: outNextHover.hovered ? Theme.bgItemHover : "transparent"

                    Text {
                        anchors.centerIn: parent
                        text: "›"
                        color: Theme.textMuted
                        font.family: Theme.textFont
                        font.pixelSize: 14
                    }

                    HoverHandler { id: outNextHover }
                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: win.audio.cycleSink(1)
                    }
                }
            }

            RowLayout {
                Layout.fillWidth: true
                spacing: 6
                visible: win.audio.sources.length > 0

                Text {
                    text: "In"
                    Layout.preferredWidth: 24
                    color: Theme.textMuted
                    font.family: Theme.textFont
                    font.pixelSize: 9
                }

                Rectangle {
                    width: 20
                    height: 20
                    radius: 5
                    color: inPrevHover.hovered ? Theme.bgItemHover : "transparent"

                    Text {
                        anchors.centerIn: parent
                        text: "‹"
                        color: Theme.textMuted
                        font.family: Theme.textFont
                        font.pixelSize: 14
                    }

                    HoverHandler { id: inPrevHover }
                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: win.audio.cycleSource(-1)
                    }
                }

                Text {
                    Layout.fillWidth: true
                    text: win.audio.sourceLabel
                    color: Theme.textSecondary
                    font.family: Theme.textFont
                    font.pixelSize: 10
                    elide: Text.ElideRight
                }

                Rectangle {
                    width: 20
                    height: 20
                    radius: 5
                    color: inNextHover.hovered ? Theme.bgItemHover : "transparent"

                    Text {
                        anchors.centerIn: parent
                        text: "›"
                        color: Theme.textMuted
                        font.family: Theme.textFont
                        font.pixelSize: 14
                    }

                    HoverHandler { id: inNextHover }
                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: win.audio.cycleSource(1)
                    }
                }
            }

            // ------------------------------------------------- app volumes
            RowLayout {
                Layout.fillWidth: true
                visible: win.audio.streams.length > 0

                Text {
                    Layout.fillWidth: true
                    text: "Apps"
                    color: Theme.textMuted
                    font.family: Theme.textFont
                    font.pixelSize: 9
                }

                Text {
                    text: win.audio.streams.length
                    color: Theme.textMuted
                    font.family: Theme.textFont
                    font.pixelSize: 9
                }
            }

            Repeater {
                model: win.audio.streams.slice(0, 3)

                RowLayout {
                    required property var modelData

                    Layout.fillWidth: true
                    spacing: 6

                    Text {
                        Layout.preferredWidth: 78
                        text: win.audio.streamLabel(modelData)
                        color: modelData.audio && modelData.audio.muted
                            ? Theme.textMuted : Theme.textSecondary
                        font.family: Theme.textFont
                        font.pixelSize: 9
                        elide: Text.ElideRight

                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: win.audio.toggleStreamMute(modelData)
                        }
                    }

                    QsSlider {
                        Layout.fillWidth: true
                        value: modelData.audio ? modelData.audio.volume : 0
                        fillColor: modelData.audio && modelData.audio.muted
                            ? Theme.textMuted : Theme.accent
                        onMoved: function(value) {
                            win.audio.setStreamVolume(modelData, value)
                        }
                    }

                    Text {
                        Layout.preferredWidth: 34
                        horizontalAlignment: Text.AlignRight
                        text: Math.round((modelData.audio
                            ? modelData.audio.volume : 0) * 100) + "%"
                        color: Theme.textMuted
                        font.family: Theme.textFont
                        font.pixelSize: 9
                    }
                }
            }

            RowLayout {
                Layout.fillWidth: true
                spacing: 12
                visible: win.brightness.percentage >= 0

                Rectangle {
                    width: 28
                    height: 28
                    radius: 6
                    color: "transparent"

                    Text {
                        anchors.centerIn: parent
                        text: "󰃠"
                        color: Theme.textSecondary
                        font.family: Theme.textFont
                        font.pixelSize: 16
                    }
                }

                QsSlider {
                    Layout.fillWidth: true
                    value: win.brightness.percentage / 100
                    onMoved: function(value) { win.brightness.setPercentage(value * 100) }
                }

                Text {
                    Layout.preferredWidth: 44
                    horizontalAlignment: Text.AlignRight
                    text: win.brightness.percentage + "%"
                    color: Theme.textSecondary
                    font.family: Theme.textFont
                    font.pixelSize: 10
                }
            }

            RowLayout {
                Layout.fillWidth: true
                spacing: 12
                visible: win.nightLight.available && win.nightLight.active

                Rectangle {
                    width: 28
                    height: 28
                    radius: 6
                    color: "transparent"

                    Text {
                        anchors.centerIn: parent
                        text: "󰖔"
                        color: Theme.accentText
                        font.family: Theme.textFont
                        font.pixelSize: 16
                    }
                }

                QsSlider {
                    Layout.fillWidth: true
                    value: (win.nightLight.temperature - 2500) / 4000
                    onMoved: function(value) {
                        win.nightLight.setTemperature(2500 + value * 4000)
                    }
                }

                Text {
                    Layout.preferredWidth: 44
                    horizontalAlignment: Text.AlignRight
                    text: win.nightLight.temperature + "K"
                    color: Theme.textSecondary
                    font.family: Theme.textFont
                    font.pixelSize: 10
                }
            }

            Rectangle {
                Layout.fillWidth: true
                implicitHeight: 36
                visible: win.updates && win.updates.count > 0
                radius: Theme.radiusControl
                color: Theme.bgItem

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 10
                    anchors.rightMargin: 8
                    spacing: 8

                    Text {
                        text: "󰚰"
                        color: Theme.accentText
                        font.family: Theme.textFont
                        font.pixelSize: 13
                    }

                    Text {
                        Layout.fillWidth: true
                        text: (win.updates ? win.updates.count : 0)
                            + ((win.updates && win.updates.count === 1)
                                ? " update" : " updates")
                        color: Theme.textSecondary
                        font.family: Theme.textFont
                        font.pixelSize: 10
                        elide: Text.ElideRight
                    }

                    Rectangle {
                        width: 62
                        height: 24
                        radius: 6
                        color: updateHover.hovered
                            ? Theme.activeBg : Theme.bgItemHover

                        Text {
                            anchors.centerIn: parent
                            text: "Update"
                            color: Theme.textPrimary
                            font.family: Theme.textFont
                            font.pixelSize: 9
                        }

                        HoverHandler { id: updateHover }
                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: if (win.updates) win.updates.openUpdater()
                        }
                    }
                }
            }

            RowLayout {
                Layout.fillWidth: true
                spacing: 8
                visible: win.battery.ready

                Text {
                    text: "Battery"
                    color: Theme.textMuted
                    font.family: Theme.textFont
                    font.pixelSize: 9
                }

                Text {
                    Layout.fillWidth: true
                    text: win.battery.timeText
                    color: Theme.textSecondary
                    font.family: Theme.textFont
                    font.pixelSize: 9
                    elide: Text.ElideRight
                }

                Text {
                    visible: win.battery.health >= 0
                    text: win.battery.health + "% health"
                    color: Theme.textMuted
                    font.family: Theme.textFont
                    font.pixelSize: 9
                }

                Rectangle {
                    visible: win.battery.chargeLimit >= 0
                    width: 70
                    height: 22
                    radius: 5
                    color: limitHover.hovered ? Theme.bgItemHover : Theme.bgItem

                    Text {
                        anchors.centerIn: parent
                        text: "Limit " + win.battery.chargeLimit + "%"
                        color: Theme.textSecondary
                        font.family: Theme.textFont
                        font.pixelSize: 9
                    }

                    HoverHandler { id: limitHover }
                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            const current = win.battery.chargeLimit;
                            const next = current >= 100 ? 60
                                : (current < 80 ? 80 : 100);
                            win.battery.setChargeLimit(next);
                        }
                    }
                }
            }

            RowLayout {
                Layout.fillWidth: true
                visible: win.monitors.monitors.length > 0

                Text {
                    Layout.fillWidth: true
                    text: "Displays"
                    color: Theme.textMuted
                    font.family: Theme.textFont
                    font.pixelSize: 9
                }
            }

            Repeater {
                model: win.monitors.monitors

                RowLayout {
                    required property var modelData

                    Layout.fillWidth: true
                    spacing: 6

                    Text {
                        Layout.preferredWidth: 64
                        text: modelData.name
                        color: Theme.textSecondary
                        font.family: Theme.textFont
                        font.pixelSize: 9
                        elide: Text.ElideRight
                    }

                    Rectangle {
                        width: 58
                        height: 22
                        radius: 5
                        color: hzHover.hovered ? Theme.bgItemHover : Theme.bgItem

                        Text {
                            anchors.centerIn: parent
                            text: win.monitors.hz(modelData)
                            color: Theme.textSecondary
                            font.family: Theme.textFont
                            font.pixelSize: 9
                        }

                        HoverHandler { id: hzHover }
                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: win.monitors.cycleRefresh(modelData)
                        }
                    }

                    Rectangle {
                        width: 38
                        height: 22
                        radius: 5
                        color: scaleHover.hovered ? Theme.bgItemHover : Theme.bgItem

                        Text {
                            anchors.centerIn: parent
                            text: win.monitors.scaleText(modelData)
                            color: Theme.textSecondary
                            font.family: Theme.textFont
                            font.pixelSize: 9
                        }

                        HoverHandler { id: scaleHover }
                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: win.monitors.cycleScale(modelData)
                        }
                    }

                    Rectangle {
                        width: 22
                        height: 22
                        radius: 5
                        color: resetHover.hovered ? Theme.bgItemHover : "transparent"

                        Text {
                            anchors.centerIn: parent
                            text: "↺"
                            color: Theme.textMuted
                            font.family: Theme.textFont
                            font.pixelSize: 12
                        }

                        HoverHandler { id: resetHover }
                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: win.monitors.resetLayout(modelData)
                        }
                    }
                }
            }

            Rectangle {
                Layout.fillWidth: true
                height: 1
                color: Theme.border
            }

            // ------------------------------------------------ notifications
            RowLayout {
                Layout.fillWidth: true
                spacing: 8

                Text {
                    Layout.fillWidth: true
                    text: "Notifications"
                    color: Theme.textPrimary
                    font.family: Theme.textFont
                    font.pixelSize: 12
                    font.weight: Font.Medium
                }

                Text {
                    visible: win.center.items.length > 0
                    text: String(win.center.items.length)
                    color: Theme.textMuted
                    font.family: Theme.textFont
                    font.pixelSize: 10
                }

                Rectangle {
                    visible: win.center.activeCount > 0
                    width: 52
                    height: 24
                    radius: 6
                    color: dismissAllHover.hovered ? Theme.bgItemHover : Theme.bgItem

                    Text {
                        anchors.centerIn: parent
                        text: "Dismiss"
                        color: Theme.textSecondary
                        font.family: Theme.textFont
                        font.pixelSize: 10
                    }

                    HoverHandler { id: dismissAllHover }

                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: win.center.dismissAll()
                    }
                }

                Rectangle {
                    visible: win.center.items.length > 0
                    width: 60
                    height: 24
                    radius: 6
                    color: viewAllHover.hovered ? Theme.bgItemHover : Theme.bgItem

                    Text {
                        anchors.centerIn: parent
                        text: "View all"
                        color: Theme.textSecondary
                        font.family: Theme.textFont
                        font.pixelSize: 10
                    }

                    HoverHandler { id: viewAllHover }

                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            win.close();
                            win.openNotifs();
                        }
                    }
                }
            }

            Text {
                Layout.fillWidth: true
                visible: win.center.items.length === 0
                text: "No notifications"
                color: Theme.textSecondary
                font.family: Theme.textFont
                font.pixelSize: 11
            }

            ListView {
                id: notifList
                Layout.fillWidth: true
                Layout.preferredHeight: Math.min(contentHeight, 144)
                visible: win.center.items.length > 0
                model: win.center.items
                spacing: 2
                clip: true
                interactive: contentHeight > height
                boundsBehavior: Flickable.StopAtBounds

                delegate: Rectangle {
                    id: notifRow
                    required property var modelData

                    readonly property var n: modelData || ({})
                    readonly property bool live: n.active === true
                    readonly property string iconPath: Icons.resolve(
                        n.image, n.icon, win.themed)

                    width: notifList.width
                    height: 44
                    radius: Theme.radiusControl
                    color: notifRow.live
                        ? (notifHover.hovered ? Theme.bgItemHover : Theme.bgItem)
                        : (notifHover.hovered ? Theme.bgItemHover : "transparent")

                    HoverHandler { id: notifHover }

                    Rectangle {
                        anchors.left: parent.left
                        anchors.verticalCenter: parent.verticalCenter
                        visible: notifRow.live
                        width: 2
                        height: 20
                        radius: 1
                        color: Theme.accent
                    }

                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            win.close();
                            win.openNotifs();
                        }
                    }

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 10
                        anchors.rightMargin: 10
                        anchors.topMargin: 8
                        anchors.bottomMargin: 8
                        spacing: 10

                        Rectangle {
                            Layout.preferredWidth: 24
                            Layout.preferredHeight: 24
                            radius: 6
                            color: Theme.bgItemHover

                            Image {
                                anchors.centerIn: parent
                                width: 16
                                height: 16
                                source: notifRow.iconPath
                                fillMode: Image.PreserveAspectFit
                                asynchronous: true
                                visible: source.toString().length > 0
                            }

                            Text {
                                anchors.centerIn: parent
                                visible: notifRow.iconPath === ""
                                text: String(notifRow.n.app || "?").charAt(0).toUpperCase()
                                color: Theme.textSecondary
                                font.family: Theme.textFont
                                font.pixelSize: 10
                                font.weight: Font.Medium
                            }
                        }

                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 2

                            Text {
                                Layout.fillWidth: true
                                text: String(notifRow.n.app || "Notification")
                                color: Theme.textMuted
                                font.family: Theme.textFont
                                font.pixelSize: 10
                                elide: Text.ElideRight
                            }

                            Text {
                                Layout.fillWidth: true
                                text: win.notificationTitle(notifRow.n)
                                color: Theme.textPrimary
                                font.family: Theme.textFont
                                font.pixelSize: 11
                                elide: Text.ElideRight
                            }
                        }

                        Rectangle {
                            visible: notifRow.live
                            width: 24
                            height: 24
                            radius: 6
                            color: dismissRowHover.hovered ? Theme.bgItemHover : "transparent"

                            Text {
                                anchors.centerIn: parent
                                text: "✕"
                                color: Theme.textMuted
                                font.pixelSize: 10
                            }

                            HoverHandler { id: dismissRowHover }

                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: win.center.dismiss(notifRow.n)
                            }
                        }
                    }
                }
            }

            Rectangle {
                Layout.fillWidth: true
                height: 1
                color: Theme.border
            }

            // ----------------------------------------------------- footer
            RowLayout {
                Layout.fillWidth: true
                spacing: 8

                Item { Layout.fillWidth: true }

                Rectangle {
                    width: 84
                    height: 28
                    radius: 6
                    color: powerHover.hovered ? Theme.activeBg : Theme.bgItem

                    RowLayout {
                        anchors.centerIn: parent
                        spacing: 6

                        Text {
                            text: "󰐥"
                            color: powerHover.hovered ? Theme.textPrimary : Theme.textSecondary
                            font.family: Theme.textFont
                            font.pixelSize: 12
                        }
                        Text {
                            text: "Power"
                            color: powerHover.hovered ? Theme.textPrimary : Theme.textSecondary
                            font.family: Theme.textFont
                            font.pixelSize: 10
                        }
                    }

                    HoverHandler { id: powerHover }

                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            win.close();
                            win.openPowerMenu();
                        }
                    }
                }
            }
        }
    }
}
