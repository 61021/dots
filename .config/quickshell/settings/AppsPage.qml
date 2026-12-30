import QtQuick
import qs
import qs.components
import qs.services

Column {
    width: parent ? parent.width : 0
    spacing: 26
    SGroup {
        title: "Default apps"
        note: "What opens links and files."
        Repeater {
            model: Prefs.data.apps?.groups ?? []
            ChoiceRow {
                required property var modelData
                icon: modelData.icon
                label: modelData.title
                options: modelData.apps
                current: modelData.current
                onChosen: id => Prefs.act("default", modelData.mimes, id)
            }
        }
    }
    SGroup {
        title: "Open at login"
        Repeater {
            model: Prefs.data.apps?.startup ?? []
            SwitchRow { required property var modelData; label: modelData.name; on: modelData.on; onToggled: Prefs.act("autostart", modelData.file, on ? "off" : "on") }
        }
    }
}
