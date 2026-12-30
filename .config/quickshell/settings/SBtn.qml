import QtQuick
import qs
import qs.components

// A text button for a row's end.
Btn {
    id: root
    property string text: ""
    property bool strong: false
    property bool danger: false
    activeFocusOnTab: true
    implicitWidth: word.implicitWidth + 28
    implicitHeight: 32
    radius: 10
    base: strong ? Theme.fgHi : danger ? Theme.alpha(Theme.error, 0.16) : Theme.bg2
    hoverTint: strong ? Qt.rgba(0, 0, 0, 0.1) : Qt.rgba(1, 1, 1, 0.06)
    T { id: word; anchors.centerIn: parent; text: root.text; font.pixelSize: 13; font.styleName: "Medium"; color: root.strong ? Theme.bg0 : root.danger ? Theme.error : Theme.fgHi }
    Rectangle { anchors.fill: parent; radius: root.radius; color: "transparent"; border.width: 2; border.color: Theme.alpha(Theme.accent, 0.75); visible: root.activeFocus }
}
