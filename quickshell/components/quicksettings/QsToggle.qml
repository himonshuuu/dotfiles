import QtQuick
import "../../config/theme.js" as Theme

// Compact three-across toggle used for DND / caffeine / night light.
Rectangle {
    id: root

    implicitHeight: 48
    radius: Theme.radiusControl
    color: root.active
        ? Theme.activeBg
        : (hover.hovered ? Theme.bgItemHover : Theme.bgItem)
    border.width: 1
    border.color: root.active ? Theme.border : "transparent"
    opacity: root.available ? 1 : 0.55

    property string glyph: ""
    property string label: ""
    property bool active: false
    property bool available: true

    signal toggled()

    Behavior on color { ColorAnimation { duration: 100 } }

    HoverHandler { id: hover }

    MouseArea {
        anchors.fill: parent
        cursorShape: root.available ? Qt.PointingHandCursor : Qt.ArrowCursor
        onClicked: if (root.available) root.toggled()
    }

    Row {
        anchors.centerIn: parent
        spacing: 6

        Text {
            anchors.verticalCenter: parent.verticalCenter
            text: root.glyph
            color: root.active ? Theme.accentText : Theme.textMuted
            font.family: Theme.textFont
            font.pixelSize: 16
        }

        Text {
            anchors.verticalCenter: parent.verticalCenter
            text: root.label
            color: root.active ? Theme.textPrimary : Theme.textSecondary
            font.family: Theme.textFont
            font.pixelSize: 10
        }
    }
}
