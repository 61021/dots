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
        onMoved: v => Sys.setEye(Math.round(v * 100))
    }
}
