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
    // services/apps/Files - debounced file search
    required property var files

    property bool isOpen: false
    property int selected: 0
    property int page: 0
    property bool keyboardActive: false

    signal opened()

    readonly property var results: catalog.results
    readonly property bool calcMode: input.text.charAt(0) === "="
    readonly property string calcResult: win.calculate(input.text.slice(1))
    readonly property bool calcValid: win.calcMode && win.calcResult !== ""
    readonly property bool showRecents: input.text === ""
        && catalog.recents.length > 0
    readonly property bool showFiles: input.text.trim().length >= 2
        && !win.calcMode && files.results.length > 0
    readonly property bool showTop: win.showRecents || win.showFiles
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
        function calc(expression: string): string { return win.calculate(expression) }
    }

    // ----------------------------------------------------------------- keys
    function open() {
        win.selected = 0
        win.page = 0
        win.keyboardActive = false
        win.files.clear()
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

    // Tiny recursive-descent calculator. Avoids eval while still handling
    // unary signs, parentheses and the four operators plus modulo.
    function calculate(expression) {
        const expr = String(expression).replace(/\s+/g, "")
        if (expr === "" || !/^[0-9+\-*/().%]+$/.test(expr)) return ""

        let pos = 0
        function peek() { return expr.charAt(pos) }

        function parseExpression() {
            let value = parseTerm()
            while (peek() === "+" || peek() === "-") {
                const op = peek()
                pos++
                const rhs = parseTerm()
                value = op === "+" ? value + rhs : value - rhs
            }
            return value
        }

        function parseTerm() {
            let value = parseFactor()
            while (peek() === "*" || peek() === "/" || peek() === "%") {
                const op = peek()
                pos++
                const rhs = parseFactor()
                if ((op === "/" || op === "%") && rhs === 0) throw "zero"
                value = op === "*" ? value * rhs
                    : op === "/" ? value / rhs : value % rhs
            }
            return value
        }

        function parseFactor() {
            if (peek() === "+") { pos++; return parseFactor() }
            if (peek() === "-") { pos++; return -parseFactor() }
            if (peek() === "(") {
                pos++
                const value = parseExpression()
                if (peek() !== ")") throw "paren"
                pos++
                return value
            }

            const start = pos
            while (/[0-9.]/.test(peek())) pos++
            if (start === pos) throw "number"
            const number = Number(expr.slice(start, pos))
            if (!isFinite(number)) throw "number"
            return number
        }

        try {
            const result = parseExpression()
            if (pos !== expr.length || !isFinite(result)) return ""
            return String(Math.round(result * 1e10) / 1e10)
        } catch (error) {
            return ""
        }
    }

    function copyCalc() {
        if (!win.calcValid) return
        Quickshell.execDetached(["wl-copy", win.calcResult])
        win.close()
    }

    function webSearch() {
        const query = input.text.trim()
        if (query === "") return
        Quickshell.execDetached(["xdg-open",
            "https://duckduckgo.com/?q=" + encodeURIComponent(query)])
        win.close()
    }

    function openFile(entry) {
        if (!entry) return
        Quickshell.execDetached(["xdg-open", entry.path])
        win.close()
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
                        if (text.charAt(0) === "=") win.files.clear()
                        else win.files.search(text)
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
                            if (win.calcValid) win.copyCalc()
                            else if (win.results.length === 0
                                     && input.text.trim() !== "") win.webSearch()
                            else win.launchSelected()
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

            Text {
                visible: win.calcValid
                Layout.maximumWidth: 180
                text: win.calcValid ? "= " + win.calcResult : ""
                color: Theme.accentText
                font.family: Theme.textFont
                font.pixelSize: 15
                elide: Text.ElideLeft
                MouseArea {
                    anchors.fill: parent
                    anchors.margins: -4
                    cursorShape: Qt.PointingHandCursor
                    onClicked: win.copyCalc()
                }
            }
        }
    }

    // --------------------------------------------------------- recents/files
    Item {
        id: topBar
        anchors.top: search.bottom
        anchors.topMargin: 16
        anchors.horizontalCenter: parent.horizontalCenter
        width: Math.min(parent.width - 120, 1040)
        height: win.showRecents ? 56
            : (win.showFiles ? 18 + Math.min(win.files.results.length, 4) * 26 : 0)
        visible: win.showTop

        Row {
            anchors.centerIn: parent
            spacing: 8
            visible: win.showRecents

            Repeater {
                model: win.showRecents ? win.catalog.recents : []

                delegate: Rectangle {
                    id: recent
                    required property var modelData

                    width: 120
                    height: 56
                    radius: 8
                    color: recentHover.hovered ? Theme.bgItemHover : Theme.bgItem

                    Column {
                        anchors.centerIn: parent
                        spacing: 3

                        Item {
                            width: 108
                            height: 24

                            Image {
                                id: recentIcon
                                anchors.centerIn: parent
                                width: 24
                                height: 24
                                source: recent.modelData.icon
                                    ? Quickshell.iconPath(recent.modelData.icon, true) : ""
                                fillMode: Image.PreserveAspectFit
                                asynchronous: true
                            }

                            Text {
                                anchors.centerIn: parent
                                visible: recentIcon.status !== Image.Ready
                                text: (recent.modelData.name || "?").charAt(0).toUpperCase()
                                color: Theme.textMuted
                                font.family: Theme.textFont
                                font.pixelSize: 12
                            }
                        }

                        Text {
                            width: 108
                            horizontalAlignment: Text.AlignHCenter
                            text: recent.modelData.name || "?"
                            color: Theme.textSecondary
                            font.family: Theme.textFont
                            font.pixelSize: 9
                            elide: Text.ElideRight
                        }
                    }

                    HoverHandler { id: recentHover }
                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: win.launch(recent.modelData)
                    }
                }
            }
        }

        Column {
            anchors.fill: parent
            spacing: 2
            visible: win.showFiles

            Text {
                width: parent.width
                text: "Files"
                color: Theme.textMuted
                font.family: Theme.textFont
                font.pixelSize: 9
            }

            Repeater {
                model: win.showFiles ? win.files.results.slice(0, 4) : []

                delegate: Rectangle {
                    id: fileRow
                    required property var modelData

                    width: parent.width
                    height: 24
                    radius: 5
                    color: fileHover.hovered ? Theme.bgItemHover : "transparent"

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 6
                        anchors.rightMargin: 8
                        spacing: 8

                        Text {
                            text: "󰈔"
                            color: Theme.textMuted
                            font.family: Theme.textFont
                            font.pixelSize: 12
                        }

                        Text {
                            Layout.fillWidth: true
                            text: fileRow.modelData.name
                            color: Theme.textPrimary
                            font.family: Theme.textFont
                            font.pixelSize: 10
                            elide: Text.ElideRight
                        }

                        Text {
                            Layout.maximumWidth: 260
                            text: fileRow.modelData.path
                            color: Theme.textMuted
                            font.family: Theme.textFont
                            font.pixelSize: 9
                            elide: Text.ElideLeft
                        }
                    }

                    HoverHandler { id: fileHover }
                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: win.openFile(fileRow.modelData)
                    }
                }
            }
        }
    }

    // ------------------------------------------------------------------- grid
    Item {
        id: gridArea
        anchors.top: topBar.visible ? topBar.bottom : search.bottom
        anchors.topMargin: topBar.visible ? 16 : 24
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottom: dots.top
        anchors.bottomMargin: 24

        MouseArea {
            anchors.fill: parent
        }

        Rectangle {
            anchors.centerIn: parent
            visible: win.results.length === 0 && !win.calcValid
                && input.text.trim() !== ""
            width: Math.min(parent.width - 80, 380)
            height: 40
            radius: 10
            color: webHover.hovered ? Theme.bgItemHover : Theme.bgItem

            Text {
                anchors.centerIn: parent
                width: parent.width - 24
                horizontalAlignment: Text.AlignHCenter
                text: "Search the web for “" + input.text.trim() + "”"
                color: Theme.textSecondary
                font.family: Theme.textFont
                font.pixelSize: 11
                elide: Text.ElideRight
            }

            HoverHandler { id: webHover }
            MouseArea {
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                onClicked: win.webSearch()
            }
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
