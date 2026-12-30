import QtQuick
import qs
import qs.components

// One of several: a round mark that fills on the picked row.
SRow {
    id: root
    property bool picked: false
    clickable: true
    Rectangle {
        anchors.verticalCenter: parent.verticalCenter
        width: 18; height: 18; radius: 9
        color: root.picked ? Theme.success : "transparent"
        border.width: root.picked ? 0 : 2
        border.color: Qt.rgba(1, 1, 1, 0.25)
        Rectangle { anchors.centerIn: parent; width: 7; height: 7; radius: 3.5; color: Theme.bg0; visible: root.picked }
    }
}
