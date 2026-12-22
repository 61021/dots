import QtQuick
import qs
import qs.components
import qs.services

// The network glyph. While Wi-Fi connects, the levels climb over a dim track
// (dot, one arc, two, three, again) until the real strength takes over.
Item {
    id: root

    readonly property bool joining: Net.joining !== ""
    property int step: 0

    implicitWidth: 16
    implicitHeight: 16

    onJoiningChanged: step = 0

    Timer {
        running: root.joining
        interval: 320
        repeat: true
        onTriggered: root.step = (root.step + 1) % 4
    }

    Icon { visible: !root.joining; path: Net.d.icon }

    Item {
        visible: root.joining
        anchors.fill: parent
        Icon { name: "wifi-track" }
        Repeater {
            model: ["wifi-none", "wifi-low", "wifi-medium", "wifi-high"]
            Icon {
                id: rung
                required property int index
                required property string modelData
                readonly property bool last: index === 3
                name: modelData
                opacity: index === root.step ? 1 : 0
                // A level leaves only once the next has faded in over it, so shared arcs never dip; the full one fades out.
                Behavior on opacity {
                    id: fade
                    SequentialAnimation {
                        PauseAnimation { duration: fade.targetValue === 0 && !rung.last ? Theme.fast : 0 }
                        NumberAnimation { duration: fade.targetValue === 1 || rung.last ? Theme.fast : 0 }
                    }
                }
            }
        }
    }
}
