import QtQuick
import qs
import qs.components

// Removes something after a second click; the first turns it into the question.
Btn {
    id: root
    property string ask: "Forget?"
    property bool armed: false
    signal confirmed
    activeFocusOnTab: true
    implicitWidth: armed ? word.implicitWidth + 24 : 32
    implicitHeight: 32
    radius: 10
    base: armed ? Theme.alpha(Theme.error, 0.16) : "transparent"
    tip: armed ? "" : ask.replace("?", "")
    onClicked: {
        if (armed) confirmed();
        armed = !armed;
        if (armed) calm.restart();
    }
    Timer { id: calm; interval: 3000; onTriggered: root.armed = false }
    Icon { anchors.centerIn: parent; name: "trash"; size: 15; opacity: 0.7; visible: !root.armed }
    T { id: word; anchors.centerIn: parent; text: root.ask; font.pixelSize: 13; color: Theme.error; visible: root.armed }
}
