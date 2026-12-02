import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import "../../config/theme.js" as Theme

// Calendar popover under the clock. The surface starts below the bar so the
// panel stays clickable; the card itself uses the same warm card tokens as
// quick settings.
PanelWindow {
    id: win

    anchors { top: true; bottom: true; left: true; right: true }
    color: "transparent"
    visible: win.isOpen || card.opacity > 0

    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "calendar"
    WlrLayershell.exclusiveZone: -1
    WlrLayershell.keyboardFocus: win.isOpen ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
    WlrLayershell.margins.top: 36

    property bool isOpen: false
    property date today: new Date()
    property date shown: new Date()
    property date selected: new Date()

    signal opened()

    readonly property int cellW: 40
    readonly property int cellH: 34

    readonly property var cells: win.buildCells()

    IpcHandler {
        target: "calendar"
        function toggle(): void { win.toggle() }
        function open(): void { win.open() }
        function hide(): void { win.close() }
        function info(): void {
            console.log("calendar open=" + win.isOpen
                + " month=" + Qt.formatDate(win.shown, "yyyy-MM"));
        }
    }

    function open() {
        win.today = new Date();
        win.selected = new Date(win.today.getFullYear(),
            win.today.getMonth(), win.today.getDate());
        win.shown = new Date(win.today.getFullYear(), win.today.getMonth(), 1);
        win.isOpen = true;
        win.opened();
        Qt.callLater(function() { keys.forceActiveFocus() });
    }

    function close() {
        win.isOpen = false;
    }

    function toggle() {
        win.isOpen ? win.close() : win.open();
    }

    function shiftMonth(delta) {
        win.shown = new Date(win.shown.getFullYear(),
            win.shown.getMonth() + delta, 1);
    }

    function goToday() {
        win.today = new Date();
        win.selected = new Date(win.today.getFullYear(),
            win.today.getMonth(), win.today.getDate());
        win.shown = new Date(win.today.getFullYear(), win.today.getMonth(), 1);
    }

    function sameDay(a, b) {
        return a.getFullYear() === b.getFullYear()
            && a.getMonth() === b.getMonth()
            && a.getDate() === b.getDate();
    }

    function buildCells() {
        const year = win.shown.getFullYear();
        const month = win.shown.getMonth();
        const first = new Date(year, month, 1);
        const offset = (first.getDay() + 6) % 7;   // Monday first
        const start = new Date(year, month, 1 - offset);
        const out = [];

        for (let i = 0; i < 42; i++) {
            const date = new Date(start.getFullYear(), start.getMonth(),
                start.getDate() + i);
            const inMonth = date.getMonth() === month
                && date.getFullYear() === year;
            out.push({
                date: date,
                day: date.getDate(),
                inMonth: inMonth,
                today: inMonth && win.sameDay(date, win.today),
                selected: win.sameDay(date, win.selected)
            });
        }
        return out;
    }

    function chooseDay(day) {
        win.selected = new Date(day.getFullYear(), day.getMonth(), day.getDate());
        if (day.getFullYear() !== win.shown.getFullYear()
            || day.getMonth() !== win.shown.getMonth())
            win.shown = new Date(day.getFullYear(), day.getMonth(), 1);
    }

    // ----------------------------------------------------------------- keys
    Item {
        id: keys
        anchors.fill: parent
        focus: win.isOpen

        Keys.onPressed: function(event) {
            if (event.key === Qt.Key_Escape) {
                win.close();
                event.accepted = true;
            } else if (event.key === Qt.Key_Left) {
                win.shiftMonth(-1);
                event.accepted = true;
            } else if (event.key === Qt.Key_Right) {
                win.shiftMonth(1);
                event.accepted = true;
            }
        }
    }

    MouseArea {
        anchors.fill: parent
        onClicked: win.close()
    }

    // ----------------------------------------------------------------- card
    Rectangle {
        id: card

        anchors.horizontalCenter: parent.horizontalCenter
        anchors.top: parent.top
        anchors.topMargin: 8
        width: 336
        height: column.implicitHeight + 32
        radius: Theme.radiusOuter
        color: Theme.bg
        border.width: 1
        border.color: Theme.border
        opacity: win.isOpen ? 1 : 0
        clip: true

        Behavior on opacity { NumberAnimation { duration: 120; easing.type: Easing.OutCubic } }

        MouseArea {
            anchors.fill: parent
        }

        Column {
            id: column
            anchors.fill: parent
            anchors.margins: 16
            spacing: 10

            // ------------------------------------------------------- header
            Item {
                width: parent.width
                height: 24

                Text {
                    anchors.left: parent.left
                    anchors.verticalCenter: parent.verticalCenter
                    text: Qt.formatDate(win.shown, "MMMM yyyy")
                    color: Theme.textPrimary
                    font.family: Theme.textFont
                    font.pixelSize: 13
                    font.weight: Font.Medium
                }

                Row {
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 2

                    Rectangle {
                        width: 24
                        height: 24
                        radius: 6
                        color: prevHover.hovered ? Theme.bgItemHover : "transparent"

                        Text {
                            anchors.centerIn: parent
                            text: "‹"
                            color: prevHover.hovered ? Theme.textPrimary : Theme.textMuted
                            font.family: Theme.textFont
                            font.pixelSize: 18
                        }

                        HoverHandler { id: prevHover }
                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: win.shiftMonth(-1)
                        }
                    }

                    Rectangle {
                        width: 24
                        height: 24
                        radius: 6
                        color: nextHover.hovered ? Theme.bgItemHover : "transparent"

                        Text {
                            anchors.centerIn: parent
                            text: "›"
                            color: nextHover.hovered ? Theme.textPrimary : Theme.textMuted
                            font.family: Theme.textFont
                            font.pixelSize: 18
                        }

                        HoverHandler { id: nextHover }
                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: win.shiftMonth(1)
                        }
                    }
                }
            }

            // -------------------------------------------------------- week
            Grid {
                anchors.horizontalCenter: parent.horizontalCenter
                columns: 7
                columnSpacing: 2

                Repeater {
                    model: ["Mon", "Tue", "Wed", "Thu", "Fri", "Sat", "Sun"]

                    Text {
                        required property var modelData
                        width: win.cellW
                        height: 16
                        horizontalAlignment: Text.AlignHCenter
                        verticalAlignment: Text.AlignVCenter
                        text: modelData
                        color: Theme.textMuted
                        font.family: Theme.textFont
                        font.pixelSize: 9
                    }
                }
            }

            // -------------------------------------------------------- days
            Grid {
                anchors.horizontalCenter: parent.horizontalCenter
                columns: 7
                columnSpacing: 2
                rowSpacing: 2

                Repeater {
                    model: win.cells

                    Item {
                        id: dayCell
                        required property var modelData

                        width: win.cellW
                        height: win.cellH

                        Rectangle {
                            anchors.centerIn: parent
                            width: 28
                            height: 28
                            radius: 14
                            color: dayCell.modelData.today
                                ? Theme.accent
                                : (dayCell.modelData.selected
                                    ? Theme.activeBg
                                    : (dayHover.hovered ? Theme.bgItemHover : "transparent"))
                            border.width: dayCell.modelData.selected
                                && !dayCell.modelData.today ? 1 : 0
                            border.color: Theme.accentText

                            Behavior on color { ColorAnimation { duration: 80 } }

                            Text {
                                anchors.centerIn: parent
                                text: dayCell.modelData.day
                                color: dayCell.modelData.inMonth
                                    ? Theme.textPrimary : Theme.textMuted
                                font.family: Theme.textFont
                                font.pixelSize: 10
                                font.weight: dayCell.modelData.today
                                    ? Font.Medium : Font.Normal
                            }
                        }

                        HoverHandler { id: dayHover }

                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: win.chooseDay(dayCell.modelData.date)
                        }
                    }
                }
            }

            Rectangle {
                width: parent.width
                height: 1
                color: Theme.border
            }

            // ------------------------------------------------------- footer
            Item {
                width: parent.width
                height: 24

                Rectangle {
                    anchors.left: parent.left
                    anchors.verticalCenter: parent.verticalCenter
                    width: 58
                    height: 24
                    radius: 6
                    color: todayHover.hovered ? Theme.bgItemHover : Theme.bgItem

                    Text {
                        anchors.centerIn: parent
                        text: "Today"
                        color: Theme.textSecondary
                        font.family: Theme.textFont
                        font.pixelSize: 10
                    }

                    HoverHandler { id: todayHover }
                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: win.goToday()
                    }
                }

                Text {
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    text: Qt.formatDate(win.selected, "ddd, dd MMM")
                    color: Theme.textMuted
                    font.family: Theme.textFont
                    font.pixelSize: 10
                }
            }
        }
    }
}
