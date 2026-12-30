import QtQuick
import qs
import qs.components
import qs.services

// A long list with a filter on top; a click picks.
Column {
    id: root
    property var items: []    // [{id, name}]
    property string current: ""
    signal chosen(string id)
    readonly property var shown: {
        const q = filter.text.trim().toLowerCase();
        return items.filter(i => q === "" || i.name.toLowerCase().includes(q)).slice(0, 60);
    }
    width: parent ? parent.width : 0
    spacing: 14
    Component.onCompleted: filter.grab()
    Field { id: filter; placeholder: "Filter"; onAccepted: if (root.shown.length > 0) root.chosen(root.shown[0].id); onCancelled: Prefs.sub = "" }
    SGroup {
        visible: root.shown.length > 0
        Repeater {
            model: root.shown
            PickRow { required property var modelData; label: modelData.name; picked: modelData.id === root.current; onClicked: root.chosen(modelData.id) }
        }
    }
    T { visible: root.shown.length === 0; width: parent.width; horizontalAlignment: Text.AlignHCenter; text: root.items.length === 0 ? "Loading" : "Nothing found"; color: Theme.fg1 }
}
