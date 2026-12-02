import QtQuick
import "../../config/theme.js" as Theme

// A quiet two-line control tile. The whole tile toggles the radio; the
// chevron only opens its detail list, the same split GNOME uses.
Rectangle {
    id: root

    implicitWidth: 168
    implicitHeight: 64
    radius: Theme.radiusItem
    color: root.active
        ? Theme.activeBg
        : (hover.hovered ? Theme.bgItemHover : Theme.bgItem)
    border.width: 1
    border.color: root.active ? Theme.border : "transparent"
    opacity: root.available ? 1 : 0.55

    property string glyph: ""
    property string label: ""
    property string detail: ""
    property bool active: false
    property bool available: true
    property bool expanded: false

    signal toggled()
    signal expandToggled()

    Behavior on color { ColorAnimation { duration: 110 } }

    HoverHandler { id: hover }

    MouseArea {
        id: tileMouse
        anchors.fill: parent
        cursorShape: root.available ? Qt.PointingHandCursor : Qt.ArrowCursor
        onClicked: if (root.available) root.toggled()
    }

    Rectangle {
        id: iconBox
        anchors.left: parent.left
        anchors.leftMargin: 12
        anchors.verticalCenter: parent.verticalCenter
        width: 32
        height: 32
        radius: Theme.radiusControl
        color: root.active ? Theme.bg : Theme.bgItemHover

        Text {
            anchors.centerIn: parent
            text: root.glyph
            color: root.active ? Theme.textPrimary : Theme.textSecondary
            font.family: Theme.textFont
            font.pixelSize: 18
        }
    }

    Column {
        anchors.left: iconBox.right
        anchors.leftMargin: 12
        anchors.right: chevron.left
        anchors.rightMargin: 8
        anchors.verticalCenter: parent.verticalCenter
        spacing: 2

        Text {
            width: parent.width
            text: root.label
            color: Theme.textPrimary
            font.family: Theme.textFont
            font.pixelSize: 12
            font.weight: Font.Medium
            elide: Text.ElideRight
        }

        Text {
            width: parent.width
            text: root.detail
            color: Theme.textSecondary
            font.family: Theme.textFont
            font.pixelSize: 10
            elide: Text.ElideRight
        }
    }

    Item {
        id: chevron
        anchors.right: parent.right
        anchors.rightMargin: 8
        anchors.verticalCenter: parent.verticalCenter
        width: 24
        height: 32

        Text {
            anchors.centerIn: parent
            text: "›"
            rotation: root.expanded ? 90 : 0
            color: chevronMouse.containsMouse ? Theme.textPrimary : Theme.textMuted
            font.family: Theme.textFont
            font.pixelSize: 18

            Behavior on rotation { NumberAnimation { duration: 140; easing.type: Easing.OutCubic } }
        }

        MouseArea {
            id: chevronMouse
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: root.expandToggled()
        }
    }

    // Signature: the same 2px rose rail the taskbar uses for the active
    // workspace, reused only for an on/expanded tile.
    Rectangle {
        anchors.left: parent.left
        anchors.leftMargin: 12
        anchors.bottom: parent.bottom
        visible: root.active || root.expanded
        width: 20
        height: 2
        radius: 1
        color: Theme.accent
    }
}
