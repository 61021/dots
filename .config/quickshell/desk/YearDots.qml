import QtQuick
import Quickshell
import qs

// The year, a dot a day: a column per week, Sunday on top. Past days lit, today brightest.
Item {
    id: root

    readonly property int gap: 8
    readonly property int year: clock.date.getFullYear()
    readonly property int offset: new Date(year, 0, 1).getDay()
    readonly property int days: Math.round((Date.UTC(year + 1, 0, 1) - Date.UTC(year, 0, 1)) / 86400000)
    readonly property int today: Math.round((Date.UTC(year, clock.date.getMonth(), clock.date.getDate()) - Date.UTC(year, 0, 1)) / 86400000)

    implicitWidth: Math.ceil((offset + days) / 7) * gap
    implicitHeight: 7 * gap

    SystemClock {
        id: clock
        precision: SystemClock.Hours
    }

    Repeater {
        model: root.days
        Rectangle {
            required property int index
            readonly property int slot: index + root.offset
            readonly property bool now: index === root.today

            width: now ? 5 : 2.5
            height: width
            radius: width / 2
            x: (Math.floor(slot / 7) + 0.5) * root.gap - width / 2
            y: (slot % 7 + 0.5) * root.gap - height / 2
            color: Theme.alpha(Theme.fgHi, now ? 1 : index < root.today ? 0.55 : 0.18)
        }
    }
}
