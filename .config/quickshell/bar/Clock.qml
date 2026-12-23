import QtQuick
import Quickshell
import qs
import qs.components
import qs.services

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

    // The middle of the time alone: the bar centres on this, and the date hangs to its right.
    readonly property real middle: row.x + now.width / 2

    implicitWidth: row.implicitWidth + 24
    implicitHeight: 26
    radius: 13
    lit: Ui.popup === "dm"
    tip: !Notifs.paused ? "" : Notifs.deadline > 0 || Notifs.deadline === -2 ? "Notifications paused " + Center.dnd.toLowerCase() : "Notifications paused"
    pressTint: Qt.rgba(1, 1, 1, 0.13)
    onClicked: Ui.toggle("dm")

    Row {
        id: row
        anchors.centerIn: parent
        spacing: 8
        T {
            id: now
            text: root.time
            color: Theme.fgHi
            font.styleName: "SemiBold"
            font.letterSpacing: 0.4
            tnum: true
        }
        T {
            text: Qt.locale("en_GB").toString(clock.date, "ddd d MMM")
            anchors.baseline: now.baseline
            color: Theme.fg1
            font.pixelSize: 11
            font.styleName: "Medium"
            font.letterSpacing: 0.4
        }
        // Only while banners are paused; the switch is in the menu this opens.
        Icon {
            anchors.verticalCenter: parent.verticalCenter
            visible: Notifs.paused
            name: "bell-slash"
            size: 14
        }
    }
}
