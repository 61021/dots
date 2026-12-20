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
        mic: [Audio.micMuted, !Audio.source ? "No input" : Audio.micMuted ? "Muted" : Audio.micApp || "On"],
        display: [!!Center.external, Center.external?.name || Center.panel?.mode || "Displays"],
        game: [!!info.effects || !!info.auto, Center.playing?.title || (info.effects ? "Manual · on" : info.auto ? "Automatic" : "Manual · off")],
        caffeine: [Center.remaining > 0, Center.remaining ? Center.remaining + " min left" : "Off"],
        phone: [Sys.phone.connected, Sys.phone.connected ? (Sys.phone.battery >= 0 ? Sys.phone.battery + "% · " : "") + (Sys.phone.syncing ? "Syncing" : Sys.phone.synced ? "In sync" : "Connected") : "Disconnected"],
        controller: [!!Center.pad, Center.pad ? (Center.pad.bat >= 0 ? Center.pad.bat + "% · " : "") + (info.pointer ? "Pointer on" : "Pointer off") : "Disconnected"],
        performance: [Power.profile === "performance", Center.temperature("k10temp", "CPU") || Center.profile],
        capture: [!!info.recording, info.recording ? "Recording" : "Region"],
        downloads: [!!info.downloads?.length, Center.downloads],
        keyboard: [Number(info.backlight) > 0, info.layout || "Layout"],
        effects: [false, "EasyEffects"],
        backup: [!!info.backup, info.backup ? "Running" : info.last || "No backup"],
        clipboard: [!!info.private, info.private ? "History paused" : "Open picker"]
    })[tileId] ?? [false, ""]
    title: ({dnd: "Do not disturb", display: "Display", game: "Game mode", caffeine: "Caffeine"})[tileId] || Center.names[tileId] || ""
    icon: Center.extras[tileId] || ""
    activeIcon: !["capture", "downloads", "clipboard"].includes(tileId)
    accent: tileId === "capture" || tileId === "mic" ? Theme.error : tileId === "game" && info.auto ? Theme.info : tileId === "performance" ? Theme.warning : Theme.success
    menu: tileId
    on: details[0]
    sub: details[1]
    onRightClicked: Center.open(tileId)
    onClicked: {
        switch (tileId) {
        case "dnd": Notifs.togglePaused(); break;
        case "mic": Audio.toggleMic(); break;
        case "caffeine": Center.act("caffeine", Center.remaining ? 0 : 30); break;
        case "capture": if (info.recording) Center.act("record", "stop"); else Center.capture("region"); break;
        case "clipboard": Ui.close(); Quickshell.execDetached([Center.home + "/.config/hypr/scripts/clipboard-picker.sh"]); break;
        case "controller": if (Center.pad) Center.pointer(); else Ui.setView(tileId); break;
        case "game": Ui.open("overlay", ""); break;
        default: Ui.setView(tileId);
        }
    }
}
