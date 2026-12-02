import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import Quickshell.Wayland
import "../../config/theme.js" as Theme

// Lightweight Activities view: live window thumbnails, click to focus.
PanelWindow {
    id: win

    anchors { top: true; bottom: true; left: true; right: true }
    color: "transparent"
    visible: win.isOpen || card.opacity > 0

    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "overview"
    WlrLayershell.exclusiveZone: -1
    WlrLayershell.keyboardFocus: win.isOpen ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
    WlrLayershell.margins.top: 36

    required property var apps

    property bool isOpen: false
    property string focusAddr: ""
    property var windows: []
    property string fingerprint: ""

    signal opened()

    IpcHandler {
        target: "overview"
        function toggle(): void { win.toggle() }
        function open(): void { win.open() }
        function hide(): void { win.close() }
        function info(): string {
            return JSON.stringify({ open: win.isOpen, windows: win.windows.length });
        }
    }

    function collect() {
        Hyprland.refreshToplevels();
        const source = Array.from(Hyprland.toplevels?.values ?? []);
        return source
            .filter(function(t) {
                const ipc = t.lastIpcObject;
                return ipc && ipc.address && ipc.mapped !== false
                    && ipc.hidden !== true;
            })
            .map(function(t) {
                const ipc = t.lastIpcObject;
                return {
                    tl: t,
                    addr: ipc.address,
                    title: ipc.title || "",
                    cls: ipc.class || "",
                    workspace: ipc.workspace ? ipc.workspace.id : 0,
                    icon: win.apps ? win.apps.iconFor(ipc.class) : ""
                };
            })
            .sort(function(a, b) {
                return (a.workspace - b.workspace)
                    || String(a.title).localeCompare(String(b.title));
            });
    }

    function open() {
        win.refresh();
        win.isOpen = true;
        win.opened();
        Qt.callLater(function() { keys.forceActiveFocus() });
    }

    function refresh() {
        const next = win.collect();
        const fingerprint = next.map(function(item) {
            return item.addr + "|" + item.title;
        }).join("\n");
        if (fingerprint === win.fingerprint) return;
        win.fingerprint = fingerprint;
        win.windows = next;
    }

    Timer {
        interval: 900
        running: win.isOpen
        repeat: true
        onTriggered: win.refresh()
    }

    onIsOpenChanged: {
        if (win.isOpen) win.refresh();
    }

    function close() { win.isOpen = false }
    function toggle() { win.isOpen ? win.close() : win.open() }

    function focus(addr) {
        if (!addr) return;
        win.close();
        focusCommit.addr = addr;
        focusCommit.restart();
    }

    Timer {
        id: focusCommit
        property string addr: ""
        interval: 100
        onTriggered: {
            if (addr === "") return;
            Hyprland.dispatch(`(function() for _, w in ipairs(hl.get_windows()) do if w.address == "${addr}" then return hl.dsp.focus({ window = w }) end end return hl.dsp.exec_cmd("true") end)()`);
            addr = "";
        }
    }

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
        opacity: 0.88
    }

    MouseArea {
        anchors.fill: parent
        onClicked: win.close()
    }

    Item {
        id: card
        anchors.fill: parent
        opacity: win.isOpen ? 1 : 0

        Behavior on opacity { NumberAnimation { duration: 120; easing.type: Easing.OutCubic } }

        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.top: parent.top
            anchors.topMargin: 20
            text: "Windows"
            color: Theme.textPrimary
            font.family: Theme.textFont
            font.pixelSize: 14
            font.weight: Font.Medium
        }

        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.top: parent.top
            anchors.topMargin: 42
            text: win.windows.length + (win.windows.length === 1
                ? " window" : " windows")
            color: Theme.textMuted
            font.family: Theme.textFont
            font.pixelSize: 9
        }

        GridView {
            id: grid

            anchors.top: parent.top
            anchors.topMargin: 74
            anchors.horizontalCenter: parent.horizontalCenter
            width: Math.min(parent.width - 120, 1040)
            height: Math.min(contentHeight, win.height - 200)
            cellWidth: width / 3
            cellHeight: 220
            clip: true
            interactive: contentHeight > height
            boundsBehavior: Flickable.StopAtBounds
            model: win.windows

            delegate: Item {
                id: cell
                required property var modelData

                width: grid.cellWidth
                height: grid.cellHeight

                Rectangle {
                    id: tile

                    anchors.fill: parent
                    anchors.margins: 8
                    radius: Theme.radiusCard
                    color: hover.hovered ? Theme.bgItemHover : Theme.bgItem
                    clip: true

                    Item {
                        id: shot
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.top: parent.top
                        anchors.bottom: label.top

                        ScreencopyView {
                            id: view
                            anchors.fill: parent
                            captureSource: cell.modelData.tl
                            live: true
                            paintCursor: false
                        }

                        Image {
                            anchors.centerIn: parent
                            width: 48
                            height: 48
                            source: cell.modelData.icon
                                ? Quickshell.iconPath(cell.modelData.icon, true) : ""
                            fillMode: Image.PreserveAspectFit
                            asynchronous: true
                            visible: !view.hasContent
                        }
                    }

                    Rectangle {
                        id: label
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.bottom: parent.bottom
                        height: 46
                        color: Theme.bg

                        Column {
                            anchors.fill: parent
                            anchors.margins: 9
                            spacing: 2

                            Text {
                                width: parent.width
                                text: cell.modelData.title
                                color: Theme.textPrimary
                                font.family: Theme.textFont
                                font.pixelSize: 11
                                elide: Text.ElideRight
                            }

                            Text {
                                width: parent.width
                                text: cell.modelData.cls + "  ·  workspace "
                                    + cell.modelData.workspace
                                color: Theme.textMuted
                                font.family: Theme.textFont
                                font.pixelSize: 9
                                elide: Text.ElideRight
                            }
                        }
                    }

                    HoverHandler { id: hover }

                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: win.focus(cell.modelData.addr)
                    }
                }
            }
        }

        Text {
            anchors.centerIn: parent
            visible: win.windows.length === 0
            text: "No open windows"
            color: Theme.textMuted
            font.family: Theme.textFont
            font.pixelSize: 12
        }
    }
}
