import QtQuick
import qs

// An inset card for a menu that opens under its row. No header: the toggle
// above already names it. `bare`: whatever holds it draws the card.
Rectangle {
    id: root

    property bool bare: false
    default property alias content: col.data
    property alias spacing: col.spacing

    width: parent ? parent.width : 0
    implicitHeight: col.implicitHeight + 16
    height: implicitHeight
    radius: 16
    color: bare ? "transparent" : Theme.bg1
    border.width: bare ? 0 : 1
    border.color: Theme.borderSoft

    // Clicks between rows stay in the menu.
    MouseArea { anchors.fill: parent }

    Column {
        id: col
        x: 8
        y: 8
        width: parent.width - 16
        spacing: 2
    }
}
