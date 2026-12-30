import QtQuick
import qs
import qs.components
import qs.services

// Shows the picked option; a click drops the list under it (drawn by SettingsWindow).
SRow {
    id: root
    property var options: []     // [{id, name}]
    property var current
    signal chosen(var id)
    value: options.find(o => o.id === current)?.name ?? "Not set"
    clickable: options.length > 1
    onClicked: Prefs.menu = { item: root, options: root.options, current: root.current, run: id => root.chosen(id) }
    readonly property bool caret: options.length > 1
    Icon { parent: root; anchors.right: parent.right; anchors.rightMargin: 14; anchors.verticalCenter: parent.verticalCenter; name: "caret-down"; size: 12; opacity: 0.6; visible: root.caret }
    endGap: caret ? 34 : 16
}
