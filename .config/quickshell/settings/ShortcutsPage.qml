import QtQuick
import qs
import qs.components
import qs.services

Column {
    width: parent ? parent.width : 0
    spacing: 26
    Repeater {
        model: (Prefs.data.keyboard?.keys ?? []).reduce((all, c) => all.concat(c.groups), [])
        SGroup {
            id: group
            required property var modelData
            title: modelData.title
            Repeater {
                model: group.modelData.rows
                SRow {
                    id: row
                    required property var modelData
                    implicitHeight: 46
                    label: modelData.desc
                    Row {
                        spacing: 4
                        Repeater {
                            model: row.modelData.keys
                            Rectangle {
                                required property string modelData
                                readonly property bool or: modelData === "or"
                                width: cap.implicitWidth + (or ? 6 : 16)
                                height: 24
                                radius: 7
                                color: or ? "transparent" : Theme.bg2
                                T { id: cap; anchors.centerIn: parent; text: parent.modelData; font.pixelSize: 12; font.styleName: "Medium"; color: parent.or ? Theme.fg1 : Theme.fg0 }
                            }
                        }
                    }
                }
            }
        }
    }
}
