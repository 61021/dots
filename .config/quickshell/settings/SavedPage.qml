import QtQuick
import qs
import qs.components
import qs.services

SGroup {
    id: root
    readonly property var nets: Prefs.data.saved?.saved ?? []
    title: nets.length + (nets.length === 1 ? " saved network" : " saved networks")
    note: "Your laptop joins these by itself. Forgetting one deletes its password."
    Repeater {
        model: root.nets
        SRow {
            id: row
            required property var modelData
            label: modelData.name
            sub: modelData.active ? "Connected" : modelData.last
            subColor: modelData.active ? Theme.success : Theme.fg1
            ForgetBtn { onConfirmed: Prefs.act("forget", row.modelData.uuid) }
        }
    }
}
