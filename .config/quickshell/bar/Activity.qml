import QtQuick
import Quickshell
import Quickshell.Services.Mpris
import qs
import qs.components
import qs.services

Btn {
    id: root
    required property real room
    readonly property var player: Mpris.players.values.find(item => item.isPlaying && item.trackTitle && (item.trackArtist || item.lengthSupported && item.length > 0)) ?? null
    readonly property var activity: {
        if (Center.dictation === "listening") return ["microphone", "Listening…", "dictate"];
        if (Center.dictation === "writing") return ["microphone", "Writing…", "dictate"];
        if (Center.data.recording) return ["camera", "Recording", "stop", "Recording. Click to stop."];
        if (Center.data.backup) return ["cloud-check", "Backing up", ""];
        if (Center.playing) return ["bt-game-controller", Center.playing.title, "overlay"];
        if (Center.remaining) return ["moon", Center.remaining + " min awake", "awake", "Staying awake. Click to stop."];
        if (Center.data.downloads?.length) return ["hard-drive", Center.data.downloads[0], ""];
        if (player && Center.prefs.media) return ["music-notes", player.trackTitle, "dm"];
        if (Center.pad) return ["bt-game-controller", Center.padLine, "bt"];
        return null;
    }
    visible: activity !== null && room >= 36
    width: Math.min(Math.max(0, room), 188, caption.implicitWidth + 44)
    height: 26
    radius: 9
    base: Center.data.recording || Center.dictation === "listening" ? Theme.alpha(Theme.error, 0.2) : Theme.bg1
    tip: activity ? activity[3] ?? activity[1] : ""
    onClicked: {
        if (!activity) return;
        if (activity[2] === "dictate") Quickshell.execDetached([Quickshell.env("HOME") + "/.local/bin/kw-dictate", "stop"]);
        else if (["dm", "overlay"].includes(activity[2])) Ui.toggle(activity[2]);
        else if (activity[2] === "stop") Center.act("record", "stop");
        else if (activity[2] === "awake") Center.act("caffeine", 0);
        else if (activity[2] === "bt") Ui.open("qs", "bt");
    }
    onMiddleClicked: if (activity?.[2] === "dm" && player?.canTogglePlaying) player.togglePlaying()
    Icon { x: 10; anchors.verticalCenter: parent.verticalCenter; size: 14; name: root.activity?.[0] || "" }
    T {
        id: caption
        anchors.verticalCenter: parent.verticalCenter
        x: 31; width: Math.max(0, parent.width - 41)
        visible: root.width > 65
        text: root.activity?.[1] || ""
        textFormat: Text.PlainText
        font.pixelSize: 12
        color: Center.data.recording ? Theme.error : Theme.fg0
    }
}
