import QtQuick
import "../../config/theme.js" as Theme

// Colored SVG from quickshell/icons. The fetch script bakes one file per theme
// tone, so this stays a plain Image with no layer effects or clipping issues.
Item {
    id: root

    property string name: ""
    property color color: Theme.textPrimary
    property int size: 16

    implicitWidth: size
    implicitHeight: size

    readonly property string tone: {
        const value = root.hex(root.color);
        if (value === root.hex(Theme.textPrimary)) return "textPrimary";
        if (value === root.hex(Theme.textSecondary)) return "textSecondary";
        if (value === root.hex(Theme.textMuted)) return "textMuted";
        if (value === root.hex(Theme.accentText)) return "accentText";
        if (value === root.hex(Theme.accent)) return "accent";
        if (value === root.hex(Theme.hot)) return "hot";
        return "textPrimary";
    }

    function hex(value) {
        var text = String(value).toLowerCase();
        if (text.length === 9 && text.indexOf("#ff") === 0)
            text = "#" + text.slice(3);
        return text;
    }

    Image {
        anchors.fill: parent
        source: root.name !== ""
            ? Qt.resolvedUrl("../../icons/" + root.tone + "/"
                + root.name + ".svg") : ""
        fillMode: Image.PreserveAspectFit
        smooth: true
        mipmap: true
        asynchronous: true
    }
}
