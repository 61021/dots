import QtQuick
import Quickshell
import qs
import qs.components
import qs.services

Toggle {
    id: root
    required property string tileId
    readonly property var info: Center.data
    readonly property var details: ({
        dnd: [Notifs.paused, Center.dnd],
        caffeine: [Center.remaining > 0, Center.remaining ? Center.remaining + " min left" : "Off"],
        phone: [Sys.phone.connected, Sys.phone.connected ? (Sys.phone.battery >= 0 ? Sys.phone.battery + "% · " : "") + (Sys.phone.syncing ? "Syncing" : Sys.phone.synced ? "In sync" : "Connected") : "Disconnected"],
        capture: [!!info.recording, info.recording ? "Recording" : "Region"],
        clipboard: [!!info.private, info.private ? "History paused" : "Open picker"]
    })[tileId] ?? [false, ""]
    title: Center.names[tileId] || ""
    icon: Center.extras[tileId] || ""
    activeIcon: !["capture", "clipboard"].includes(tileId)
    accent: tileId === "capture" ? Theme.error : Theme.success
    menu: tileId
    on: details[0]
    sub: details[1]
    onClicked: {
        switch (tileId) {
        case "dnd": Notifs.togglePaused(); break;
        case "caffeine": Center.act("caffeine", Center.remaining ? 0 : 30); break;
        case "capture": if (info.recording) Center.act("record", "stop"); else Center.capture("region"); break;
        case "clipboard": Ui.close(); Quickshell.execDetached([Center.home + "/.config/hypr/scripts/clipboard-picker.sh"]); break;
        default: Ui.setView(tileId);
        }
    }
}
