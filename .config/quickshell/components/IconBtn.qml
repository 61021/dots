import QtQuick
import qs

// A small icon-only button (rescan, disconnect, eject); always carries a tooltip.
Btn {
    id: root

    property string icon: ""
    property bool pulse: false

    implicitWidth: 24
    implicitHeight: 24
    radius: 8

    Icon {
        id: glyph
        anchors.centerIn: parent
        name: root.icon
        size: 12
        opacity: 0.7
        SequentialAnimation on opacity {
            running: root.pulse
            loops: Animation.Infinite
            alwaysRunToEnd: true
            NumberAnimation { to: 0.2; duration: 700; easing.type: Easing.InOutSine }
            NumberAnimation { to: 0.7; duration: 700; easing.type: Easing.InOutSine }
        }
    }
}
