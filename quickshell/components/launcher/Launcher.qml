import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import "../../config/theme.js" as Theme

// GNOME-style app grid (SUPER+A): a search pill over a paginated grid of app
// icons. The top bar stays visible; the grid starts below it.
PanelWindow {
    id: win

    anchors { top: true; bottom: true; left: true; right: true }
    color: "transparent"
    visible: win.isOpen

    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "launcher"
    WlrLayershell.exclusiveZone: -1
    WlrLayershell.keyboardFocus: win.isOpen ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
    WlrLayershell.margins.top: 36

    // services/apps/Catalog - gives us results + launch()
    required property var catalog

    property bool isOpen: false
    property int selected: 0
    property int page: 0
    property bool keyboardActive: false

    signal opened()

    readonly property var results: catalog.results
    readonly property int columns: 7
    readonly property int rowsPerPage: 5
    readonly property int pageSize: columns * rowsPerPage
    readonly property int pageCount: Math.max(1, Math.ceil(results.length / pageSize))
    readonly property var pageEntries: results.slice(
        page * pageSize, page * pageSize + pageSize)
    readonly property int cellW: 160
    readonly property int cellH: 136

    IpcHandler {
        target: "launcher"
        function toggle(): void { win.toggle() }
        function open(): void { win.open() }
        function hide(): void { win.close() }
    }

    // ----------------------------------------------------------------- keys
    function open() {
        win.selected = 0
        win.page = 0
        win.keyboardActive = false
        input.text = ""
        win.isOpen = true
        win.opened()
        Qt.callLater(function() { input.forceActiveFocus() })
    }

    function close() {
        win.isOpen = false
    }

    function toggle() {
        win.isOpen ? win.close() : win.open()
    }

    function launch(entry) {
        if (!entry) return
        win.close()
        win.catalog.launch(entry)
    }

    function launchSelected() {
        win.launch(win.results[win.selected])
    }

    function move(dx, dy) {
        const n = win.results.length
        if (n === 0) return

        win.keyboardActive = true
        let i = win.selected
        if (dx !== 0) i = (i + dx + n) % n
        if (dy !== 0) i = Math.max(0, Math.min(n - 1, i + dy * win.columns))

        win.selected = i
        win.page = Math.floor(i / win.pageSize)
    }

    function changePage(delta) {
        if (win.pageCount < 2) return
        win.page = (win.page + delta + win.pageCount) % win.pageCount
        win.selected = win.page * win.pageSize
        win.keyboardActive = true
    }

    // the query shrinks the grid under us - keep the selection real
    onResultsChanged: {
        if (win.results.length === 0) {
            win.selected = 0
            win.page = 0
            return
        }
        if (win.selected >= win.results.length)
            win.selected = win.results.length - 1
        if (win.page >= win.pageCount)
            win.page = win.pageCount - 1
    }

    // -------------------------------------------------------------- backdrop
    Rectangle {
        anchors.fill: parent
        color: Theme.bg
        opacity: 0.9
    }

    // click anywhere but the search/grid -> close
    MouseArea {
        anchors.fill: parent
        onClicked: win.close()
    }

    // ----------------------------------------------------------------- search
    Rectangle {
        id: search
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.top: parent.top
        anchors.topMargin: 20
        width: 460
        height: 44
        radius: 22
        color: Theme.bgItem
        border.width: 1
        border.color: input.activeFocus ? Theme.accentText : Theme.border

        MouseArea {
            anchors.fill: parent
            onClicked: input.forceActiveFocus()
        }

        RowLayout {
            anchors.fill: parent
            anchors.leftMargin: 16
            anchors.rightMargin: 16
            spacing: 10

            Text {
                text: "󰍉"
                color: input.activeFocus ? Theme.accentText : Theme.textMuted
                font.family: Theme.textFont
                font.pixelSize: 16
            }

            Item {
                Layout.fillWidth: true
                Layout.fillHeight: true

                Text {
                    anchors.fill: parent
                    verticalAlignment: Text.AlignVCenter
                    text: "Search applications"
                    color: Theme.textMuted
                    font.family: Theme.textFont
                    font.pixelSize: 15
                    visible: input.text === ""
                }

                TextInput {
                    id: input
                    anchors.fill: parent
                    verticalAlignment: TextInput.AlignVCenter
                    color: Theme.textPrimary
                    selectionColor: Theme.accent
                    selectedTextColor: Theme.textPrimary
                    font.family: Theme.textFont
                    font.pixelSize: 15
                    focus: win.isOpen
                    clip: true

                    onTextChanged: {
                        win.catalog.query = text
                        win.selected = 0
                        win.page = 0
                        win.keyboardActive = false
                    }

                    Keys.onPressed: function(event) {
                        if (event.key === Qt.Key_Escape) {
                            win.close()
                            event.accepted = true
                        } else if (event.key === Qt.Key_Return
                                   || event.key === Qt.Key_Enter) {
                            win.launchSelected()
                            event.accepted = true
                        } else if (event.key === Qt.Key_Down) {
                            win.move(0, 1)
                            event.accepted = true
                        } else if (event.key === Qt.Key_Up) {
                            win.move(0, -1)
                            event.accepted = true
                        } else if (event.key === Qt.Key_Right) {
                            if (input.text === "") {
                                win.move(1, 0)
                                event.accepted = true
                            }
                        } else if (event.key === Qt.Key_Left) {
                            if (input.text === "") {
                                win.move(-1, 0)
                                event.accepted = true
                            }
                        } else if (event.key === Qt.Key_PageDown) {
                            win.changePage(1)
                            event.accepted = true
                        } else if (event.key === Qt.Key_PageUp) {
                            win.changePage(-1)
                            event.accepted = true
                        }
                    }
                }
            }
        }
    }

    // ------------------------------------------------------------------- grid
    Item {
        id: gridArea
        anchors.top: search.bottom
        anchors.topMargin: 24
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottom: dots.top
        anchors.bottomMargin: 24

        MouseArea {
            anchors.fill: parent
        }

        Grid {
            anchors.centerIn: parent
            columns: win.columns
            rowSpacing: 10
            columnSpacing: 10

            Repeater {
                model: win.pageEntries

                delegate: Item {
                    id: cell
                    required property int index
                    required property var modelData

                    readonly property int globalIndex: win.page * win.pageSize + index
                    readonly property bool current: win.keyboardActive
                        && globalIndex === win.selected

                    width: win.cellW
                    height: win.cellH

                    Rectangle {
                        id: tile
                        anchors.horizontalCenter: parent.horizontalCenter
                        anchors.top: parent.top
                        anchors.topMargin: 4
                        width: 92
                        height: 92
                        radius: 18
                        color: cell.current
                            ? Theme.activeBg
                            : (hover.hovered ? Theme.bgItem : "transparent")
                        border.width: cell.current ? 1 : 0
                        border.color: Theme.border

                        Behavior on color { ColorAnimation { duration: 100 } }

                        Image {
                            id: appIcon
                            anchors.centerIn: parent
                            width: 64
                            height: 64
                            fillMode: Image.PreserveAspectFit
                            asynchronous: true
                            source: cell.modelData.icon
                                ? Quickshell.iconPath(cell.modelData.icon, true) : ""
                        }

                        Text {
                            anchors.centerIn: parent
                            visible: appIcon.status !== Image.Ready
                            text: (cell.modelData.name || "?").charAt(0).toUpperCase()
                            color: Theme.textMuted
                            font.family: Theme.textFont
                            font.pixelSize: 26
                        }
                    }

                    Text {
                        anchors.top: tile.bottom
                        anchors.topMargin: 8
                        anchors.horizontalCenter: parent.horizontalCenter
                        width: parent.width - 12
                        horizontalAlignment: Text.AlignHCenter
                        text: cell.modelData.name || "?"
                        color: cell.current || hover.hovered
                            ? Theme.textPrimary : Theme.textSecondary
                        font.family: Theme.textFont
                        font.pixelSize: 11
                        elide: Text.ElideRight
                        maximumLineCount: 2
                        wrapMode: Text.Wrap
                    }

                    HoverHandler { id: hover }

                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: win.launch(cell.modelData)
                    }
                }
            }
        }
    }

    // ------------------------------------------------------------- page dots
    Row {
        id: dots
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: parent.bottom
        anchors.bottomMargin: 30
        spacing: 8
        visible: win.pageCount > 1

        Repeater {
            model: win.pageCount

            Rectangle {
                required property int index
                width: 7
                height: 7
                radius: 4
                color: index === win.page ? Theme.accentText : Theme.border

                MouseArea {
                    anchors.fill: parent
                    anchors.margins: -5
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        win.page = index
                        win.selected = index * win.pageSize
                        win.keyboardActive = true
                    }
                }
            }
        }
    }
}
