import QtQuick
import qs.components

// The whole row flips the switch.
SRow {
    id: root
    property bool on: false
    signal toggled
    clickable: true
    onClicked: toggled()
    Switch { on: root.on; onToggled: root.toggled() }
}
