import QtQuick
import "../../config/theme.js" as Theme

// One-value slider on the same 4px rhythm as the panel rows. The fill and
// knob are not animated while dragging; the service is the source of truth.
Item {
    id: root

    implicitHeight: 28
    property real value: 0
    property color fillColor: Theme.accent
    property color trackColor: Theme.bgItem
    property color knobColor: Theme.textPrimary

    property bool dragging: false
    property real dragValue: 0

    readonly property real shown: root.dragging
        ? root.dragValue
        : Math.max(0, Math.min(1, root.value))

    signal moved(real value)

    Rectangle {
        id: track
        anchors.verticalCenter: parent.verticalCenter
        width: parent.width
        height: 8
        radius: 4
        color: root.trackColor
    }

    Rectangle {
        anchors.verticalCenter: track.verticalCenter
        width: Math.max(track.height, track.width * root.shown)
        height: track.height
        radius: track.radius
        color: root.fillColor
    }

    Rectangle {
        anchors.verticalCenter: track.verticalCenter
        x: Math.max(0, Math.min(root.width - width, track.width * root.shown - width / 2))
        width: 12
        height: 12
        radius: 6
        color: root.knobColor
    }

    MouseArea {
        anchors.fill: parent
        anchors.topMargin: -8
        anchors.bottomMargin: -8
        cursorShape: Qt.PointingHandCursor

        onPressed: function(mouse) {
            root.dragging = true
            root.apply(mouse.x)
        }
        onPositionChanged: function(mouse) {
            if (pressed) root.apply(mouse.x)
        }
        onReleased: {
            root.dragging = false
            root.moved(root.dragValue)
        }
        onCanceled: root.dragging = false
    }

    function apply(x) {
        root.dragValue = Math.max(0, Math.min(1, x / root.width))
        root.moved(root.dragValue)
    }
}
