import QtQuick
import Quickshell
import qs
import qs.components

// 12-hour time with no AM/PM (on purpose) and the date; opens the date menu.
Btn {
    id: root

    SystemClock {
        id: clock
        precision: SystemClock.Minutes
    }
    readonly property string time: {
        const d = clock.date;
        const h = d.getHours() % 12 || 12;
        return String(h).padStart(2, "0") + ":" + String(d.getMinutes()).padStart(2, "0");
    }

    implicitWidth: row.implicitWidth + 28
    implicitHeight: 30
    radius: 10
    lit: Ui.popup === "dm"
    pressTint: Qt.rgba(1, 1, 1, 0.13)
    onClicked: Ui.toggle("dm")

    Row {
        id: row
        anchors.centerIn: parent
        spacing: 12
        T {
            text: root.time
            color: Theme.fgHi
            font.pixelSize: Theme.barText
            font.styleName: "SemiBold"
            font.letterSpacing: 0.4
            tnum: true
        }
        T {
            text: Qt.locale("en_GB").toString(clock.date, "ddd d MMM")
            color: Theme.fg1
            font.pixelSize: Theme.barText
            font.styleName: "Medium"
            font.letterSpacing: 0.6
        }
    }
}
