import QtQuick
import qs
import qs.services

// The laptop battery in the style of Phosphor's battery-*-fill, drawn wider and without the tip: an
// outline, a gap and a block inside in five equal levels, amber or red when low. On a charger a bolt
// stands to its right.
Item {
    id: root

    readonly property int steps: Math.max(1, Math.round(Power.fill * 5))

    width: Power.plugged ? 26.5 : 19
    height: 10

    Rectangle {
        width: 19
        height: 10
        radius: 2
        color: "transparent"
        border.width: 1
        border.color: Theme.fg0

        Rectangle {
            x: 2; y: 2; height: 6; radius: 0.75
            width: 3 * root.steps
            color: Power.plugged ? Theme.fg0 : Power.level === "critical" ? Theme.error : Power.level === "low" ? Theme.warning : Theme.fg0
        }
    }
    // Its ink is inset 1.15 px on the left: 2.65 px of air after the outline.
    Icon { visible: Power.plugged; x: 20.5; y: 1.5; size: 7; name: "lightning-fill" }
}
