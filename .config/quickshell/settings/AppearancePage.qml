import QtQuick
import qs
import qs.components
import qs.services

Column {
    id: root
    width: parent ? parent.width : 0
    spacing: 26
    readonly property var d: Prefs.data.appearance ?? ({})
    SGroup {
        title: "Wallpaper"
        aside: SBtn { text: "Add picture"; onClicked: Prefs.act("wallpaper-add") }
        Rectangle {
            readonly property bool isRow: true
            width: parent.width
            height: grid.implicitHeight + 24
            radius: 14
            color: Theme.bg1
            Grid {
                id: grid
                x: 12; y: 12
                columns: 3
                spacing: 12
                Repeater {
                    model: root.d.walls ?? []
                    Rectangle {
                        id: tile
                        required property string modelData
                        readonly property bool picked: modelData === root.d.wall
                        width: (root.width - 48) / 3
                        height: Math.round(width * 0.625)
                        radius: 10
                        color: Theme.bg2
                        activeFocusOnTab: true
                        function use(): void {
                            Prefs.put("appearance", { wall: modelData });
                            Prefs.act("wallpaper", modelData);
                        }
                        Keys.onReturnPressed: use()
                        Keys.onSpacePressed: use()
                        ClipImage { anchors.fill: parent; radius: 10; source: "file://" + tile.modelData }
                        Rectangle { anchors.fill: parent; anchors.margins: -4; radius: 14; color: "transparent"; border.width: 2; border.color: tile.picked ? Theme.fgHi : Theme.alpha(Theme.accent, 0.6); visible: tile.picked || tile.activeFocus || over.hovered; opacity: tile.picked || tile.activeFocus ? 1 : 0.4 }
                        HoverHandler { id: over; cursorShape: Qt.PointingHandCursor }
                        TapHandler { onTapped: tile.use() }
                    }
                }
            }
        }
    }
    SGroup {
        title: "Windows"
        SwitchRow { label: "Window animations"; sub: "Windows and workspaces slide and fade"; on: root.d.animations === true; onToggled: Prefs.hypr("appearance", "animations", !on) }
    }
}
