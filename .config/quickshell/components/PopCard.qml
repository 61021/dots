import QtQuick
import qs

// A menu card under the bar: a short drop out from under it with a fade in,
// and a short lift back with a fade out. Never from the centre or an edge.
Rectangle {
    id: root

    property bool shown: false
    property real offset: -8
    property int inMs: Theme.menuIn
    property int outMs: Theme.menuOut

    opacity: 0
    visible: opacity > 0
    transform: Translate { y: root.offset }
    radius: 22
    color: Qt.rgba(0, 0, 0, 0.8)
    border.width: 1
    border.color: Qt.rgba(1, 1, 1, 0.1)

    states: State {
        name: "in"
        when: root.shown
        PropertyChanges {
            root.opacity: 1
            root.offset: 0
        }
    }
    transitions: [
        Transition {
            to: "in"
            NumberAnimation { properties: "opacity,offset"; duration: root.inMs; easing.type: Easing.BezierSpline; easing.bezierCurve: Theme.out }
        },
        Transition {
            from: "in"
            NumberAnimation { properties: "opacity,offset"; duration: root.outMs; easing.type: Easing.BezierSpline; easing.bezierCurve: Theme.inOut }
        }
    ]

    // The card's own ground: a click on it folds an open menu, never closes the card.
    MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.AllButtons
        onClicked: Ui.view = ""
        onWheel: wheel => wheel.accepted = true
    }
}
