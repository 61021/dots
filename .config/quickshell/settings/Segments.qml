import QtQuick
import qs
import qs.components

// Two to four options side by side.
Rectangle {
    id: root
    property var options: []   // [{id, name}]
    property var current
    signal chosen(var id)
    implicitWidth: line.implicitWidth + 6
    implicitHeight: 34
    radius: 11
    color: Theme.bg2
    Row {
        id: line
        x: 3; y: 3
        Repeater {
            model: root.options
            Btn {
                id: part
                required property var modelData
                readonly property bool picked: modelData.id === root.current
                activeFocusOnTab: true
                implicitWidth: name.implicitWidth + 26
                implicitHeight: 28
                radius: 8
                base: picked ? "#484848" : "transparent"
                onClicked: root.chosen(modelData.id)
                T { id: name; anchors.centerIn: parent; text: part.modelData.name; font.pixelSize: 13; font.styleName: part.picked ? "SemiBold" : "Regular"; color: part.picked ? Theme.fgHi : Theme.fg0 }
                Rectangle { anchors.fill: parent; radius: 8; color: "transparent"; border.width: 2; border.color: Theme.alpha(Theme.accent, 0.75); visible: part.activeFocus }
            }
        }
    }
}
