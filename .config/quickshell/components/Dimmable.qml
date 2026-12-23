import QtQuick
import QtQuick.Effects
import qs

// Steps back while another part of the menu is open, as in GNOME: dimmer and
// slightly out of focus, and a click on it only folds what is open.
Item {
    id: root

    property bool dimmed: false
    property real passRight: 0   // a strip on the right that stays clickable (a toggle's arrow)
    property bool overflows: false   // draws past its own bounds, which the blur's layer would cut off
    default property alias content: holder.data

    property real dim: dimmed ? 1 : 0
    Behavior on dim {
        id: fade
        NumberAnimation { duration: fade.targetValue > 0 ? Theme.fast : Ui.popup === "" ? 0 : Theme.menuOut; easing.type: Easing.OutCubic }
    }

    Item {
        id: holder
        anchors.fill: parent
        opacity: 1 - 0.55 * root.dim
        layer.enabled: root.dim > 0 && !root.overflows
        layer.effect: MultiEffect {
            blurEnabled: true
            blur: root.dim
            blurMax: 6
        }
    }
    MouseArea {
        anchors.fill: parent
        anchors.rightMargin: root.passRight
        // Gone, not just disabled, while idle: every MouseArea sets the arrow
        // cursor, so an idle one on top would take the hand off what is under it.
        visible: root.dimmed
        hoverEnabled: true
        acceptedButtons: Qt.AllButtons
        onPressed: Ui.view = ""
        onWheel: wheel => wheel.accepted = true
    }
}
