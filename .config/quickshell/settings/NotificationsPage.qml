import QtQuick
import qs
import qs.components
import qs.services

Column {
    width: parent ? parent.width : 0
    spacing: 26
    readonly property var apps: Array.from(new Set(Array.from(Notifs.mutedApps).concat(Notifs.all.map(e => e.app)))).filter(Boolean).sort()
    id: root
    SGroup {
        SwitchRow { label: "Do not disturb"; sub: Notifs.paused ? Center.dnd : "Hides banners; critical alerts still show"; on: Notifs.paused; onToggled: Notifs.togglePaused() }
        SRow {
            visible: !Notifs.paused
            label: "Quiet for a while"
            SBtn { text: "30 min"; onClicked: Notifs.pauseUntil(Date.now() + 1800000) }
            SBtn { text: "1 hour"; onClicked: Notifs.pauseUntil(Date.now() + 3600000) }
        }
        SwitchRow { label: "Quiet during games"; on: Center.prefs.gameDnd; onToggled: Center.prefs.gameDnd = !Center.prefs.gameDnd }
        SwitchRow { label: "Group by app"; sub: "Stacks an app's notifications in the date menu"; on: Notifs.grouped; onToggled: Notifs.toggleGroup() }
    }
    SGroup {
        title: "Banners by app"
        note: "Apps show up here once they have sent a notification."
        Repeater {
            model: root.apps
            SwitchRow { required property string modelData; label: modelData; on: !Notifs.mutedApps.includes(modelData); onToggled: Notifs.mute(modelData) }
        }
        SRow { visible: root.apps.length === 0; label: "Nothing yet"; labelColor: Theme.fg1 }
    }
}
