import QtQuick
import QtQuick.Effects

// Monochrome SVG from quickshell/icons. Colorization keeps one source file per
// icon while still supporting muted / primary / accent states.
Item {
    id: root

    property string name: ""
    property color color: "#f4e4d6"
    property int size: 16

    implicitWidth: size
    implicitHeight: size

    Image {
        anchors.fill: parent
        source: root.name !== ""
            ? Qt.resolvedUrl("../../icons/" + root.name + ".svg") : ""
        fillMode: Image.PreserveAspectFit
        smooth: true
        mipmap: true
        asynchronous: true
        layer.enabled: true
        layer.effect: MultiEffect {
            colorization: 1.0
            colorizationColor: root.color
        }
    }
}
