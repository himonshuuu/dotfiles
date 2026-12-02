import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import "../../config/theme.js" as Theme
import "Binds.js" as Binds

// Searchable is overkill here; a calm two-tone list is enough.
PanelWindow {
    id: win

    anchors { top: true; bottom: true; left: true; right: true }
    color: "transparent"
    visible: win.isOpen || card.opacity > 0

    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "cheatsheet"
    WlrLayershell.exclusiveZone: -1
    WlrLayershell.keyboardFocus: win.isOpen ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
    WlrLayershell.margins.top: 36

    property bool isOpen: false

    signal opened()

    readonly property var rows: {
        const out = [];
        for (const group of Binds.groups) {
            out.push({ kind: "header", title: group.title });
            for (const item of group.items)
                out.push({ kind: "item", keys: item.keys, label: item.label });
        }
        return out;
    }

    IpcHandler {
        target: "cheatsheet"
        function toggle(): void { win.toggle() }
        function open(): void { win.open() }
        function hide(): void { win.close() }
        function info(): string {
            return JSON.stringify({ open: win.isOpen, rows: win.rows.length });
        }
    }

    function open() {
        win.isOpen = true;
        win.opened();
        Qt.callLater(function() { keys.forceActiveFocus() });
    }

    function close() { win.isOpen = false }
    function toggle() { win.isOpen ? win.close() : win.open() }

    Item {
        id: keys
        anchors.fill: parent
        focus: win.isOpen

        Keys.onPressed: function(event) {
            if (event.key === Qt.Key_Escape) {
                win.close();
                event.accepted = true;
            } else if (event.key === Qt.Key_Down) {
                list.contentY = Math.min(
                    Math.max(0, list.contentHeight - list.height),
                    list.contentY + 40);
                event.accepted = true;
            } else if (event.key === Qt.Key_Up) {
                list.contentY = Math.max(0, list.contentY - 40);
                event.accepted = true;
            }
        }
    }

    Rectangle {
        anchors.fill: parent
        color: Theme.bg
        opacity: 0.84
    }

    MouseArea {
        anchors.fill: parent
        onClicked: win.close()
    }

    Rectangle {
        id: card

        anchors.centerIn: parent
        width: 680
        height: 24 + 10 + list.height + 32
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

        Item {
            anchors.top: parent.top
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.topMargin: 16
            anchors.leftMargin: 18
            anchors.rightMargin: 18
            height: 24

            Text {
                anchors.left: parent.left
                anchors.verticalCenter: parent.verticalCenter
                text: "Keyboard shortcuts"
                color: Theme.textPrimary
                font.family: Theme.textFont
                font.pixelSize: 14
                font.weight: Font.Medium
            }

            Text {
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                text: "Escape to close"
                color: Theme.textMuted
                font.family: Theme.textFont
                font.pixelSize: 9
            }
        }

        ListView {
            id: list

            anchors.top: parent.top
            anchors.topMargin: 50
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.leftMargin: 18
            anchors.rightMargin: 18
            height: Math.min(contentHeight, win.height - 180)
            clip: true
            model: win.rows
            spacing: 0
            boundsBehavior: Flickable.StopAtBounds
            interactive: contentHeight > height

            delegate: Item {
                id: row
                required property var modelData

                width: list.width
                height: modelData.kind === "header" ? 28 : 24

                Text {
                    visible: row.modelData.kind === "header"
                    anchors.left: parent.left
                    anchors.bottom: parent.bottom
                    anchors.bottomMargin: 2
                    text: row.modelData.kind === "header"
                        ? row.modelData.title.toUpperCase() : ""
                    color: Theme.textMuted
                    font.family: Theme.textFont
                    font.pixelSize: 9
                    font.letterSpacing: 1
                }

                Rectangle {
                    visible: row.modelData.kind === "item"
                    anchors.left: parent.left
                    anchors.verticalCenter: parent.verticalCenter
                    width: 190
                    height: 20
                    radius: 5
                    color: Theme.bgItem

                    Text {
                        anchors.centerIn: parent
                        text: row.modelData.kind === "item"
                            ? row.modelData.keys : ""
                        color: Theme.textSecondary
                        font.family: Theme.textFont
                        font.pixelSize: 10
                    }
                }

                Text {
                    visible: row.modelData.kind === "item"
                    anchors.left: parent.left
                    anchors.leftMargin: 202
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    text: row.modelData.kind === "item"
                        ? row.modelData.label : ""
                    color: Theme.textPrimary
                    font.family: Theme.textFont
                    font.pixelSize: 10
                    elide: Text.ElideRight
                }
            }
        }
    }
}
