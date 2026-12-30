import QtQuick
import Quickshell
import qs
import qs.components
import qs.services

Column {
    width: parent ? parent.width : 0
    spacing: 26
    readonly property var p: Sys.phone
    id: root
    SGroup {
        SRow {
            icon: "device-mobile"
            label: root.p.name || "Phone"
            sub: root.p.connected ? [root.p.syncing ? "Syncing" : root.p.synced ? "In sync" : "Connected", root.p.charging ? "charging" : ""].filter(Boolean).join(", ") : "Not connected. It connects at home and on your phone's hotspot."
            subColor: root.p.connected ? Theme.success : Theme.fg1
            value: root.p.battery >= 0 ? root.p.battery + "%" : ""
        }
    }
    SGroup {
        SRow { label: "Phone files"; sub: "The folder both of them keep in sync"; clickable: true; nav: true; onClicked: Quickshell.execDetached([Center.home + "/.local/bin/phone", "open"]) }
        SRow { label: "Ring my phone"; sub: "Makes it play a sound so you can find it"; enabled: root.p.connected; SBtn { text: "Ring"; onClicked: Quickshell.execDetached([Center.home + "/.local/bin/phone", "ring"]) } }
        SRow { label: "Show the phone's screen here"; sub: "Needs USB debugging allowed for this laptop"; clickable: true; nav: true; onClicked: Apps.run(["scrcpy"], "") }
    }
}
