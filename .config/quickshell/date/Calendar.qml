import QtQuick
import Quickshell
import qs
import qs.components

// Month grid: Sunday first, six fixed rows (one wholly in the next month stays blank), Friday and Saturday muted (the
// weekend here). `reset()` jumps back to this month; the date menu calls it on
// every open.
Column {
    id: root

    property int offset: 0        // months from now, as asked
    property int shownOffset: 0   // what the grid shows (swaps mid-fade)
    property int dir: 0

    SystemClock {
        id: clock
        precision: SystemClock.Hours
    }
    readonly property date today: clock.date
    readonly property var names: ["Su", "Mo", "Tu", "We", "Th", "Fr", "Sa"]
    readonly property var months: ["January", "February", "March", "April", "May", "June", "July", "August", "September", "October", "November", "December"]
    readonly property var dayNames: ["Sunday", "Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday"]

    readonly property var view: {
        const t = today;
        const first = new Date(t.getFullYear(), t.getMonth() + shownOffset, 1);
        const start = new Date(first.getFullYear(), first.getMonth(), 1 - first.getDay());
        const cells = [];
        for (let i = 0; i < 42; i++) {
            const d = new Date(start.getFullYear(), start.getMonth(), start.getDate() + i);
            const sunday = new Date(start.getFullYear(), start.getMonth(), start.getDate() + i - i % 7);
            cells.push({
                d: d.getDate(),
                cur: d.getMonth() === first.getMonth(),
                blank: i >= 7 && sunday.getMonth() !== first.getMonth(),
                today: d.getFullYear() === t.getFullYear() && d.getMonth() === t.getMonth() && d.getDate() === t.getDate(),
                we: d.getDay() === 5 || d.getDay() === 6
            });
        }
        return { month: months[first.getMonth()], year: first.getFullYear(), cells: cells };
    }

    function reset(): void {
        swap.stop();
        offset = 0;
        shownOffset = 0;
        grid.opacity = 1;
        slide.x = 0;
    }
    function go(to: int): void {
        if (to === offset) return;
        dir = to > offset ? 1 : -1;
        offset = to;
        swap.restart();
    }
    // The old month fades out, the new one settles in from the side it came from.
    SequentialAnimation {
        id: swap
        NumberAnimation { target: grid; property: "opacity"; to: 0; duration: 70 }
        ScriptAction {
            script: {
                root.shownOffset = root.offset;
                slide.x = 10 * root.dir;
            }
        }
        ParallelAnimation {
            NumberAnimation { target: grid; property: "opacity"; to: 1; duration: 140 }
            NumberAnimation { target: slide; property: "x"; to: 0; duration: Theme.expand; easing.type: Easing.BezierSpline; easing.bezierCurve: Theme.out }
        }
    }

    width: 7 * 40
    spacing: 8

    Item {
        width: parent.width
        height: 40
        Column {
            x: 6
            anchors.verticalCenter: parent.verticalCenter
            spacing: 2
            Row {
                spacing: 7
                T { text: root.view.month; color: Theme.fgHi; font.pixelSize: 16; font.styleName: "SemiBold" }
                T { text: root.view.year; color: Theme.fg1; font.pixelSize: 16; tnum: true }
            }
            T {
                text: root.dayNames[root.today.getDay()] + " " + root.today.getDate() + " " + root.months[root.today.getMonth()]
                font.pixelSize: 11
                color: Theme.fg1
            }
        }
        Row {
            anchors.right: parent.right
            anchors.rightMargin: 2
            anchors.verticalCenter: parent.verticalCenter
            spacing: 4
            Btn {
                anchors.verticalCenter: parent.verticalCenter
                width: label.implicitWidth + 20
                height: 24
                radius: 8
                readonly property bool away: root.offset !== 0
                base: away ? Theme.alpha(Theme.accent, 0.1) : "transparent"
                onClicked: root.go(0)
                Behavior on color { ColorAnimation { duration: Theme.fast } }
                T {
                    id: label
                    anchors.centerIn: parent
                    text: "Today"
                    font.pixelSize: 11
                    font.styleName: "SemiBold"
                    color: parent.away ? Theme.accent : Theme.fg1
                }
            }
            Btn {
                width: 26; height: 26; radius: 8
                tip: "Previous month"
                onClicked: root.go(root.offset - 1)
                Icon { anchors.centerIn: parent; name: "caret-left"; size: 12; opacity: 0.8 }
            }
            Btn {
                width: 26; height: 26; radius: 8
                tip: "Next month"
                onClicked: root.go(root.offset + 1)
                Icon { anchors.centerIn: parent; name: "caret-right"; size: 12; opacity: 0.8 }
            }
        }
    }

    Column {
        id: grid
        width: parent.width
        spacing: 3
        transform: Translate { id: slide }

        Row {
            Repeater {
                model: root.names
                T {
                    required property string modelData
                    required property int index
                    width: 40
                    height: 22
                    horizontalAlignment: Text.AlignHCenter
                    text: modelData
                    font.pixelSize: 11
                    font.styleName: "SemiBold"
                    font.letterSpacing: 0.3
                    color: root.shownOffset === 0 && index === root.today.getDay() ? Theme.accent : Theme.fg1
                }
            }
        }
        Grid {
            columns: 7
            rowSpacing: 3
            Repeater {
                model: root.view.cells
                Item {
                    required property var modelData
                    width: 40
                    height: 32
                    Rectangle {
                        anchors.fill: parent
                        anchors.leftMargin: 1
                        anchors.rightMargin: 1
                        radius: 10
                        color: parent.modelData.today ? Theme.accent : "transparent"
                    }
                    T {
                        anchors.centerIn: parent
                        text: parent.modelData.d
                        tnum: true
                        font.styleName: parent.modelData.today ? "SemiBold" : "Regular"
                        color: parent.modelData.today ? Theme.bg0 : parent.modelData.we || !parent.modelData.cur ? Theme.fg1 : Theme.fg0
                        opacity: parent.modelData.blank ? 0 : parent.modelData.cur || parent.modelData.today ? 1 : 0.3
                    }
                }
            }
        }
    }
}
