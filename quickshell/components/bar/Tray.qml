import QtQuick
import Quickshell
import Quickshell.Services.SystemTray
import "../../config/theme.js" as Theme

// StatusNotifier tray. Left click activates, middle sends secondary activate,
// right click opens the DBus menu anchored to the bar.
Item {
    id: root

    required property var window

    property var items: []

    implicitWidth: row.implicitWidth
    implicitHeight: 20
    visible: items.length > 0

    Component.onCompleted: root.refresh()

    Timer {
        interval: 2000
        running: true
        repeat: true
        onTriggered: root.refresh()
    }

    function refresh() {
        const next = SystemTray.items.values
            ? Array.from(SystemTray.items.values) : [];
        if (next.length === root.items.length) {
            var same = true;
            for (var i = 0; i < next.length; i++)
                if (next[i] !== root.items[i]) { same = false; break }
            if (same) return;
        }
        root.items = next;
    }

    Row {
        id: row
        anchors.centerIn: parent
        spacing: 4

        Repeater {
            model: root.items

            delegate: Item {
                id: item
                required property var modelData

                readonly property string iconSource: {
                    const icon = modelData.icon || "";
                    if (icon.indexOf("file://") === 0) return icon;
                    if (icon.indexOf("/") === 0) return "file://" + icon;
                    return Quickshell.iconPath(icon !== ""
                        ? icon : "application-x-executable", true);
                }

                width: 18
                height: 20

                Image {
                    anchors.centerIn: parent
                    width: 16
                    height: 16
                    source: item.iconSource
                    fillMode: Image.PreserveAspectFit
                    asynchronous: true
                }

                Rectangle {
                    anchors.right: parent.right
                    anchors.bottom: parent.bottom
                    width: 3
                    height: 3
                    radius: 1.5
                    color: Theme.accentText
                    visible: item.modelData.status === Status.NeedsAttention
                }

                MouseArea {
                    anchors.fill: parent
                    hoverEnabled: true
                    acceptedButtons: Qt.LeftButton | Qt.MiddleButton | Qt.RightButton
                    cursorShape: Qt.PointingHandCursor

                    onClicked: function(mouse) {
                        if (mouse.button === Qt.RightButton
                            || item.modelData.onlyMenu) {
                            if (item.modelData.hasMenu)
                                item.modelData.display(root.window,
                                    mouse.x, root.height + 4);
                            else if (mouse.button === Qt.RightButton)
                                item.modelData.secondaryActivate();
                        } else if (mouse.button === Qt.MiddleButton) {
                            item.modelData.secondaryActivate();
                        } else {
                            item.modelData.activate();
                        }
                    }

                    onWheel: function(wheel) {
                        item.modelData.scroll(wheel.angleDelta.y, false);
                    }
                }
            }
        }
    }
}
