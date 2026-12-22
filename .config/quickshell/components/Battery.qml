import QtQuick
import qs
import qs.services

// The laptop battery as a gauge: an outline filled to the charge, white, amber or red when low off the
// charger. On a charger a bolt sits in the middle: light on the empty part, dark where the fill covers it.
Rectangle {
    id: root

    // Five set levels: a fill to the exact percent left slivers that read as a glitch.
    readonly property int steps: Math.max(1, Math.round(Power.fill * 5))

    // Phosphor's line and tight corner, drawn wide so the charge reads finely.
    width: 19.5
    height: 10
    radius: 2
    color: "transparent"
    border.width: 1
    border.color: Theme.fg0

    Icon { visible: Power.plugged; x: 5.75; y: 1; size: 8; name: "lightning-fill" }
    Rectangle {
        x: 1; y: 1; height: 8
        width: 3.5 * root.steps
        clip: true
        color: Power.plugged ? Theme.fg0 : Power.level === "critical" ? Theme.error : Power.level === "low" ? Theme.warning : Theme.fg0
        Behavior on color { ColorAnimation { duration: Theme.fast } }
        Icon { visible: Power.plugged; x: 4.75; y: 0; size: 8; name: "lightning-fill-dark" }
    }
}
