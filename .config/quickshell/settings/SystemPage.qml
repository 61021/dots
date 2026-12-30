import QtQuick
import qs
import qs.components
import qs.services

Column {
    id: root
    width: parent ? parent.width : 0
    spacing: 26
    readonly property var d: Prefs.data.system ?? ({})
    function day(iso: string): string { const [y, m, n] = (iso || "").split("-").map(Number); return y ? n + "/" + m + "/" + y : "Never"; }
    Column {
        width: parent.width
        spacing: 4
        Icon { anchors.horizontalCenter: parent.horizontalCenter; name: "laptop"; size: 72; opacity: 0.9 }
        T { width: parent.width; horizontalAlignment: Text.AlignHCenter; text: root.d.host ?? ""; font.pixelSize: 24; font.styleName: "SemiBold"; color: Theme.fgHi }
        T { width: parent.width; horizontalAlignment: Text.AlignHCenter; text: root.d.model ?? ""; color: Theme.fg1 }
    }
    SGroup {
        title: "Software"
        SRow { label: "Software update"; sub: "Last updated " + root.day(root.d.updated) + " · " + (root.d.packages ?? 0) + " packages"; SBtn { text: "Update"; onClicked: Apps.run(["kitty", "--hold", Center.home + "/.local/bin/kw", "update"], "") } }
        SRow { label: "Backup"; sub: "Last backup " + root.day(root.d.backup); SBtn { text: "Back up"; onClicked: Apps.run(["kitty", "--hold", Center.home + "/.local/bin/kw", "backup"], "") } }
    }
    SGroup {
        title: "Date and time"
        SRow { label: "Time zone"; value: (root.d.zone ?? "").replace(/_/g, " "); clickable: true; nav: true; onClicked: Prefs.sub = "zones" }
        SwitchRow { label: "Set the clock from the internet"; on: root.d.ntp === true; onToggled: Prefs.act("ntp", on ? "off" : "on") }
    }
    SGroup {
        title: "Storage"
        Repeater {
            model: root.d.disks ?? []
            SRow {
                id: disk
                required property var modelData
                label: modelData.title
                sub: modelData.line
                Rectangle {
                    anchors.verticalCenter: parent.verticalCenter
                    width: 220; height: 8; radius: 4
                    color: Qt.rgba(1, 1, 1, 0.12)
                    Rectangle { width: Math.max(8, parent.width * disk.modelData.used); height: 8; radius: 4; color: disk.modelData.used > 0.92 ? Theme.error : Theme.fg0 }
                }
            }
        }
    }
    SGroup {
        title: "This laptop"
        SRow { label: "Processor"; value: root.d.cpu ?? "" }
        SRow { label: "Memory"; value: root.d.memory ?? "" }
        Repeater { model: root.d.gpus ?? []; SRow { required property string modelData; label: "Graphics"; value: modelData } }
        SRow { label: "System"; value: root.d.os ?? "" }
        SRow { label: "Kernel"; value: root.d.kernel ?? "" }
        SRow { label: "Hyprland"; value: root.d.hyprland ?? "" }
        SRow { label: "Firmware"; value: root.d.bios ?? "" }
        SRow { label: "Up for"; value: root.d.uptime ?? "" }
    }
}
