import QtQuick
import qs
import qs.components
import qs.services

// Sound outputs, as in GNOME's volume menu: the active one carries the check.
MenuCard {
    Repeater {
        model: Audio.sinks
        MenuRow {
            required property var modelData
            icon: modelData.icon
            label: modelData.label
            checkable: true
            picked: modelData.active
            onClicked: Audio.setSink(modelData.name)
        }
    }
    Sep { visible: Audio.sinks.length > 0 }
    MenuRow {
        icon: "gear-six"
        label: "Sound settings"
        onClicked: Audio.mixer()
    }
}
