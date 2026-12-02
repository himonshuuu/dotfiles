import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import "../../config/theme.js" as Theme

// SUPER+V clipboard picker. Text rows and decoded image thumbnails.
PanelWindow {
    id: win

    anchors { top: true; bottom: true; left: true; right: true }
    color: "transparent"
    visible: win.isOpen || card.opacity > 0

    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "clipboard"
    WlrLayershell.exclusiveZone: -1
    WlrLayershell.keyboardFocus: win.isOpen ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
    WlrLayershell.margins.top: 36

    required property var clipboard

    property bool isOpen: false
    property int selected: 0

    signal opened()

    readonly property var filtered: win.filter(win.clipboard.entries, input.text)

    IpcHandler {
        target: "clipboard"
        function toggle(): void { win.toggle() }
        function open(): void { win.open() }
        function hide(): void { win.close() }
        function info(): string {
            return JSON.stringify({
                open: win.isOpen,
                entries: win.clipboard.entries.length
            });
        }
    }

    function filter(entries, query) {
        const needle = String(query || "").trim().toLowerCase();
        if (needle === "") return entries;
        return entries.filter(function(entry) {
            return String(entry.preview).toLowerCase().indexOf(needle) >= 0;
        });
    }

    function open() {
        win.clipboard.refresh();
        input.text = "";
        win.selected = 0;
        win.isOpen = true;
        win.opened();
        Qt.callLater(function() { input.forceActiveFocus() });
    }

    function close() { win.isOpen = false }
    function toggle() { win.isOpen ? win.close() : win.open() }

    function choose(index) {
        const entry = win.filtered[index];
        if (!entry) return;
        win.close();
        win.clipboard.copy(entry);
    }

    onFilteredChanged: if (win.selected >= win.filtered.length)
        win.selected = Math.max(0, win.filtered.length - 1)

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

    Rectangle {
        anchors.fill: parent
        color: Theme.bg
        opacity: 0.82
    }

    MouseArea {
        anchors.fill: parent
        onClicked: win.close()
    }

    Rectangle {
        id: card

        anchors.centerIn: parent
        width: 640
        height: Math.min(540, win.height - 80)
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
            anchors.fill: parent
            anchors.margins: 16
            spacing: 10

            RowLayout {
                Layout.fillWidth: true

                Text {
                    Layout.fillWidth: true
                    text: "Clipboard"
                    color: Theme.textPrimary
                    font.family: Theme.textFont
                    font.pixelSize: 14
                    font.weight: Font.Medium
                }

                Text {
                    text: win.filtered.length + (win.filtered.length === 1
                        ? " item" : " items")
                    color: Theme.textMuted
                    font.family: Theme.textFont
                    font.pixelSize: 9
                }
            }

            Rectangle {
                Layout.fillWidth: true
                height: 38
                radius: 19
                color: Theme.bgItem
                border.width: 1
                border.color: input.activeFocus ? Theme.accentText : Theme.border

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 12
                    anchors.rightMargin: 12
                    spacing: 8

                    Text {
                        text: "󰅍"
                        color: Theme.textMuted
                        font.family: Theme.textFont
                        font.pixelSize: 14
                    }

                    Item {
                        Layout.fillWidth: true
                        Layout.fillHeight: true

                        Text {
                            anchors.fill: parent
                            verticalAlignment: Text.AlignVCenter
                            visible: input.text === ""
                            text: "Search clipboard"
                            color: Theme.textMuted
                            font.family: Theme.textFont
                            font.pixelSize: 11
                        }

                        TextInput {
                            id: input
                            anchors.fill: parent
                            verticalAlignment: TextInput.AlignVCenter
                            color: Theme.textPrimary
                            selectionColor: Theme.accent
                            selectedTextColor: Theme.textPrimary
                            font.family: Theme.textFont
                            font.pixelSize: 11
                            clip: true
                            onTextChanged: win.selected = 0

                            Keys.onPressed: function(event) {
                            if (event.key === Qt.Key_Escape) {
                                win.close();
                                event.accepted = true;
                            } else if (event.key === Qt.Key_Down) {
                                if (win.filtered.length > 0)
                                    win.selected = Math.min(win.filtered.length - 1,
                                        win.selected + 1);
                                list.positionViewAtIndex(win.selected, ListView.Contain);
                                event.accepted = true;
                            } else if (event.key === Qt.Key_Up) {
                                win.selected = Math.max(0, win.selected - 1);
                                list.positionViewAtIndex(win.selected, ListView.Contain);
                                event.accepted = true;
                            } else if (event.key === Qt.Key_Return
                                       || event.key === Qt.Key_Enter) {
                                win.choose(win.selected);
                                event.accepted = true;
                            }
                        }
                    }
                }
            }
        }

            Text {
                Layout.fillWidth: true
                visible: !win.clipboard.available
                text: "cliphist is not installed. Install it with: sudo pacman -S cliphist"
                color: Theme.hot
                font.family: Theme.textFont
                font.pixelSize: 10
                wrapMode: Text.Wrap
            }

            Text {
                Layout.fillWidth: true
                visible: win.clipboard.available && win.filtered.length === 0
                text: input.text === "" ? "Clipboard history is empty" : "No matches"
                color: Theme.textMuted
                font.family: Theme.textFont
                font.pixelSize: 10
            }

            ListView {
                id: list
                Layout.fillWidth: true
                Layout.fillHeight: true
                visible: win.filtered.length > 0
                clip: true
                model: win.filtered
                spacing: 2
                boundsBehavior: Flickable.StopAtBounds
                currentIndex: win.selected
                highlightFollowsCurrentItem: false

                delegate: Rectangle {
                    id: row
                    required property int index
                    required property var modelData

                    width: list.width
                    height: 50
                    radius: Theme.radiusControl
                    color: index === win.selected
                        ? Theme.activeBg
                        : (rowHover.hovered ? Theme.bgItemHover : "transparent")

                    HoverHandler { id: rowHover }

                    Rectangle {
                        anchors.left: parent.left
                        anchors.verticalCenter: parent.verticalCenter
                        width: 2
                        height: 22
                        radius: 1
                        color: Theme.accent
                        visible: index === win.selected
                    }

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 10
                        anchors.rightMargin: 10
                        anchors.topMargin: 6
                        anchors.bottomMargin: 6
                        spacing: 10

                        Rectangle {
                            Layout.preferredWidth: 52
                            Layout.preferredHeight: 36
                            radius: 5
                            color: Theme.bgItem
                            clip: true

                            Text {
                                anchors.centerIn: parent
                                visible: !row.modelData.image
                                text: "󰅍"
                                color: Theme.textMuted
                                font.family: Theme.textFont
                                font.pixelSize: 16
                            }

                            Image {
                                id: thumb
                                anchors.fill: parent
                                fillMode: Image.PreserveAspectCrop
                                asynchronous: true
                                visible: row.modelData.image
                                source: row.modelData.image
                                    ? "file://" + row.modelData.path : ""
                            }

                            Process {
                                command: ["sh", "-c",
                                    "mkdir -p /tmp/qs-clipboard; cliphist decode \"$1\" > \"$2\"",
                                    "qs-clip", String(row.modelData.id),
                                    row.modelData.path]
                                running: row.modelData.image
                                onExited: {
                                    thumb.source = "";
                                    thumb.source = "file://" + row.modelData.path;
                                }
                            }
                        }

                        Text {
                            Layout.fillWidth: true
                            text: row.modelData.image
                                ? "Image" : String(row.modelData.preview)
                            color: Theme.textPrimary
                            font.family: Theme.textFont
                            font.pixelSize: 11
                            elide: Text.ElideRight
                            maximumLineCount: 2
                            wrapMode: Text.Wrap
                        }
                    }

                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            win.selected = row.index;
                            win.choose(row.index);
                        }
                    }
                }
            }
        }
    }
}
