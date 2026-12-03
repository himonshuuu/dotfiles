import QtQuick
import "../common"
import "../../config/theme.js" as Theme

// Mic / speaker / screen-share activity cluster; each glyph toggles its side.
Rectangle {
    id: pill

    implicitHeight: 30
    implicitWidth: row.implicitWidth + 8
    color: "transparent"

    required property var activity

    Row {
        id: row
        anchors.centerIn: parent
        spacing: 10

        Icon {
            id: micGlyph
            anchors.verticalCenter: parent.verticalCenter
            name: pill.activity.micMuted ? "microphone-off" : "microphone"
            color: pill.activity.micMuted ? Theme.hot
                 : pill.activity.speaking ? Theme.hot
                 : pill.activity.micOpen ? Theme.textPrimary
                 : Theme.textMuted
            size: 18

            MouseArea {
                anchors.fill: parent
                anchors.margins: -4
                cursorShape: Qt.PointingHandCursor
                onClicked: pill.activity.toggleMic()
            }
        }

        Icon {
            id: spkGlyph
            anchors.verticalCenter: parent.verticalCenter
            name: pill.activity.speakerMuted ? "volume-mute" : "volume-high"
            color: pill.activity.speakerMuted ? Theme.hot
                 : pill.activity.sounding ? Theme.hot
                 : pill.activity.speakerOpen ? Theme.textPrimary
                 : Theme.textMuted
            size: 18

            MouseArea {
                anchors.fill: parent
                anchors.margins: -4
                cursorShape: Qt.PointingHandCursor
                onClicked: pill.activity.toggleSpeaker()
            }
        }

        Icon {
            id: scrGlyph
            anchors.verticalCenter: parent.verticalCenter
            name: pill.activity.privateScreen
                ? "screen-share-off" : "screen-share"
            color: pill.activity.privateScreen || pill.activity.capturing
                ? Theme.hot : Theme.textMuted
            size: 18

            MouseArea {
                anchors.fill: parent
                anchors.margins: -4
                cursorShape: Qt.PointingHandCursor
                onClicked: pill.activity.togglePrivate()
            }
        }
    }
}
