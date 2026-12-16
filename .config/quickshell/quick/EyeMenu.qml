import QtQuick
import qs
import qs.components
import qs.services

// Eye comfort strength: 0 is neutral, 100 the warmest.
MenuCard {
    BigSlider {
        id: bar
        width: parent.width
        inset: true
        value: Vars.eye.strength / 100
        // scripts/eye-comfort.sh's map: 6500K to 2500K, linear in mireds, to the nearest 100K.
        valueText: v => Math.round(1e6 / (1e6 / 6500 + v * (1e6 / 2500 - 1e6 / 6500)) / 100) * 100 + "K"
        onMoved: v => Sys.setEye(Math.round(v * 100))
    }
}
