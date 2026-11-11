import QtQuick
import QtQuick.Layouts
import QtQuick.Effects
import Quickshell
import Quickshell.Wayland
import Quickshell.Io
import "../../config/theme.js" as Theme

// Wallpaper picker (SUPER+SHIFT+W) - draws wallpaper.files, applies on click.
PanelWindow {
    id: win

    anchors { top: true; bottom: true; left: true; right: true }
    color: "transparent"
    visible: win.isOpen

    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "wallpicker"
    WlrLayershell.exclusiveZone: -1
    WlrLayershell.keyboardFocus: win.isOpen ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

    // services/wallpaper/Wallpaper.qml
    required property var wallpaper

    property bool isOpen: false
    property int selected: 0

    readonly property int cols: 4
    readonly property int cellW: 210
    readonly property int cellH: 158
    readonly property int rows: Math.min(Math.max(Math.ceil(wallpaper.files.length / cols), 1), 4)

    function currentIndex() {
        for (let i = 0; i < wallpaper.files.length; i++)
            if (wallpaper.files[i] === wallpaper.current) return i
        return -1
    }

    IpcHandler {
        target: "wallpicker"
        function toggle(): void { win.toggle() }
        function open(): void { win.open() }
        function hide(): void { win.close() }
    }

    function open() {
        win.isOpen = true
        const cur = win.currentIndex()
        win.selected = cur >= 0 ? cur : 0
        Qt.callLater(function() {
            grid.positionViewAtIndex(win.selected, GridView.Contain)
            keys.forceActiveFocus()
        })
    }

    // the first grab can land before the layer surface is focused
    onVisibleChanged: if (visible) Qt.callLater(function() { keys.forceActiveFocus() })

    function close() { win.isOpen = false }

    function toggle() { win.isOpen ? win.close() : win.open() }

    function move(delta) {
        const n = wallpaper.files.length
        if (n === 0) return
        win.selected = Math.max(0, Math.min(n - 1, win.selected + delta))
        grid.positionViewAtIndex(win.selected, GridView.Contain)
    }

    function apply(index) {
        const path = wallpaper.files[index]
        if (!path) return
        win.close()
        wallpaper.apply(path)
    }

    Rectangle {
        anchors.fill: parent
        color: Theme.bg
        opacity: 0.55
    }

    MouseArea {
        anchors.fill: parent
        onClicked: win.close()
    }

    Item {
        id: keys
        anchors.fill: parent
        focus: win.isOpen

        Keys.onPressed: function(event) {
            if (event.key === Qt.Key_Escape) {
                win.close(); event.accepted = true
            } else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
                win.apply(win.selected); event.accepted = true
            } else if (event.key === Qt.Key_Right) {
                win.move(1); event.accepted = true
            } else if (event.key === Qt.Key_Left) {
                win.move(-1); event.accepted = true
            } else if (event.key === Qt.Key_Down) {
                win.move(win.cols); event.accepted = true
            } else if (event.key === Qt.Key_Up) {
                win.move(-win.cols); event.accepted = true
            }
        }
    }

    Rectangle {
        id: panel
        anchors.centerIn: parent
        width: win.cols * win.cellW + 30
        height: 58 + win.rows * win.cellH + 26
        radius: Theme.radiusOuter
        color: Theme.bg

        ColumnLayout {
            anchors.fill: parent
            anchors.topMargin: 16
            anchors.leftMargin: 15
            anchors.rightMargin: 15
            anchors.bottomMargin: 13
            spacing: 10

            RowLayout {
                Layout.fillWidth: true
                Layout.preferredHeight: 32
                spacing: 10

                Text {
                    text: "Wallpapers"
                    color: Theme.textPrimary
                    font.family: Theme.textFont
                    font.pixelSize: 15
                }

                Text {
                    text: wallpaper.files.length + " in ~/Pictures/Wallpapers"
                    color: Theme.textMuted
                    font.family: Theme.textFont
                    font.pixelSize: 12
                }

                Item { Layout.fillWidth: true }

                Rectangle {
                    id: randomBtn
                    Layout.preferredWidth: 96
                    Layout.preferredHeight: 28
                    radius: 8
                    color: randomHover.hovered ? Theme.bgItemHover : Theme.bgItem

                    Text {
                        anchors.centerIn: parent
                        text: "Random"
                        color: Theme.textPrimary
                        font.family: Theme.textFont
                        font.pixelSize: 12
                    }

                    HoverHandler { id: randomHover }
                    TapHandler {
                        onTapped: { win.close(); wallpaper.random() }
                    }
                }
            }

            Item {
                Layout.fillWidth: true
                Layout.preferredHeight: win.rows * win.cellH

                GridView {
                    id: grid
                    anchors.fill: parent
                    clip: true
                    boundsBehavior: Flickable.StopAtBounds
                    cellWidth: win.cellW
                    cellHeight: win.cellH
                    model: wallpaper.files

                    delegate: Item {
                        id: cell
                        width: grid.cellWidth
                        height: grid.cellH

                        required property var modelData
                        required property int index

                        readonly property bool isCurrent: modelData === wallpaper.current
                        readonly property bool isSelected: index === win.selected

                        Rectangle {
                            id: thumb
                            anchors.horizontalCenter: parent.horizontalCenter
                            anchors.top: parent.top
                            anchors.topMargin: 4
                            width: win.cellW - 14
                            height: Math.round((win.cellW - 14) * 9 / 16)
                            radius: 10
                            color: cell.isCurrent || cell.isSelected ? Theme.activeBg
                                : (hover.hovered ? Theme.bgItemHover : Theme.bgItem)

                            Image {
                                id: img
                                anchors.fill: parent
                                source: cell.modelData
                                fillMode: Image.PreserveAspectCrop
                                asynchronous: true
                                smooth: true
                                visible: false
                            }

                            Rectangle {
                                id: imgMask
                                anchors.fill: parent
                                radius: thumb.radius
                                visible: false
                                layer.enabled: true
                            }

                            MultiEffect {
                                anchors.fill: parent
                                source: img
                                maskSource: imgMask
                                maskEnabled: true
                                opacity: cell.isCurrent || cell.isSelected || hover.hovered ? 1 : 0.8
                            }

                            Rectangle {
                                anchors.centerIn: parent
                                visible: cell.isCurrent
                                width: badge.implicitWidth + 16
                                height: 22
                                radius: 6
                                color: Theme.accent

                                Text {
                                    id: badge
                                    anchors.centerIn: parent
                                    text: "Current"
                                    color: Theme.textPrimary
                                    font.family: Theme.textFont
                                    font.pixelSize: 11
                                }
                            }

                            Rectangle {
                                anchors.fill: parent
                                radius: parent.radius
                                color: "transparent"
                                border.width: cell.isCurrent ? 2 : 1
                                border.color: cell.isCurrent ? Theme.accent : Theme.textMuted
                                opacity: cell.isCurrent ? 1 : (cell.isSelected ? 0.45 : 0)
                            }
                        }

                        Text {
                            anchors.top: thumb.bottom
                            anchors.topMargin: 7
                            anchors.left: parent.left
                            anchors.right: parent.right
                            anchors.leftMargin: 7
                            anchors.rightMargin: 7
                            horizontalAlignment: Text.AlignHCenter
                            text: cell.modelData.split("/").pop()
                            color: cell.isCurrent || cell.isSelected ? Theme.textPrimary : Theme.textMuted
                            elide: Text.ElideMiddle
                            font.family: Theme.textFont
                            font.pixelSize: 11
                        }

                        HoverHandler {
                            id: hover
                        }

                        TapHandler {
                            onTapped: win.apply(cell.index)
                        }
                    }
                }

                Text {
                    anchors.centerIn: parent
                    visible: wallpaper.files.length === 0
                    text: "No images in ~/Pictures/Wallpapers"
                    color: Theme.textMuted
                    font.family: Theme.textFont
                    font.pixelSize: 13
                }
            }
        }
    }
}
