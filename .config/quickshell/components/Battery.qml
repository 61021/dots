import QtQuick
import qs
import qs.services

// The laptop battery in the style of Phosphor's battery-*-fill, drawn wider: an outline, a gap and a
// block inside in five equal levels, amber or red when low. On a charger the body is solid with a bolt,
// as in battery-charging-fill.
Item {
    id: root

    readonly property int steps: Math.max(1, Math.round(Power.fill * 5))

    width: 21
    height: 10

    Rectangle {
        width: 19
        height: 10
        radius: 2
        color: Power.plugged ? Theme.fg0 : "transparent"
        border.width: 1
        border.color: Theme.fg0

        Rectangle {
            visible: !Power.plugged
            x: 2; y: 2; height: 6; radius: 0.75
            width: 3 * root.steps
            color: Power.level === "critical" ? Theme.error : Power.level === "low" ? Theme.warning : Theme.fg0
        }
        // The bolt sits off centre in its 256 box, as Phosphor drew it: 116 across, 128 down.
        Icon { visible: Power.plugged; x: 9.5 - size * 116 / 256; y: 5 - size / 2; size: 18; name: "battery-bolt" }
    }
    Rectangle { x: 20; y: 3; width: 1; height: 4; radius: 0.5; color: Theme.fg0 }
}
