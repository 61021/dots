import QtQuick
import qs

// The focus ring: shown on the item the keyboard is on, and only while the
// keyboard is what is driving the menu (a pointer move hides it).
Rectangle {
    property Item host: parent

    anchors.fill: parent
    radius: host.radius ?? 0
    color: "transparent"
    border.width: 2
    border.color: Theme.alpha(Theme.accent, 0.75)
    visible: host.activeFocus && Ui.keyNav
}
