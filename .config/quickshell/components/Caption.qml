import QtQuick
import qs

// A small label naming a group of rows inside a menu card.
T {
    width: parent ? parent.width : 0
    height: 26
    leftPadding: 10
    topPadding: 4
    font.pixelSize: 11
    font.styleName: "SemiBold"
    font.letterSpacing: 0.3
    color: Theme.fg1
}
