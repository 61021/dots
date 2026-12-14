import QtQuick
import qs
import qs.components
import qs.services

MenuCard {
    Repeater {
        model: [
            { value: "performance", icon: "qs-lightning", label: "Performance" },
            { value: "balanced", icon: "qs-scales", label: "Balanced" },
            { value: "power-saver", icon: "qs-leaf", label: "Power saver" }
        ]
        MenuRow {
            required property var modelData
            icon: modelData.icon
            label: modelData.label
            checkable: true
            picked: Power.profile === modelData.value
            onClicked: Power.setProfile(modelData.value)
        }
    }
}
