import QtQuick
import qs

Item {
    width: parent ? parent.width : 0
    implicitHeight: 7
    height: implicitHeight
    Rectangle {
        x: 6
        y: 4
        width: parent.width - 12
        height: 1
        color: Theme.borderSoft
    }
}
