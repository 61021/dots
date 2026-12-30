import QtQuick
import qs
import qs.components
import qs.services

// The list a ChoiceRow drops: under the row, or over it when there is no room below.
MouseArea {
    id: root
    readonly property var menu: Prefs.menu
    property int at: 0
    visible: menu !== null
    onPressed: Prefs.menu = null
    onWheel: Prefs.menu = null
    onMenuChanged: {
        if (!menu) {
            if (activeFocus) parent.forceActiveFocus();
            return;
        }
        const p = menu.item.mapToItem(root, 0, 0);
        const want = Math.min(menu.options.length * 38 + 12, 330);
        card.width = 260;
        card.height = want;
        card.x = p.x + menu.item.width - card.width;
        card.y = p.y + menu.item.height + 4 + want < height - 8 ? p.y + menu.item.height + 4 : Math.max(8, p.y - want - 4);
        at = Math.max(0, menu.options.findIndex(o => o.id === menu.current));
        list.positionViewAtIndex(at, ListView.Contain);
        forceActiveFocus();
    }
    function choose(i: int): void {
        const m = menu;
        Prefs.menu = null;
        if (m && m.options[i].id !== m.current) m.run(m.options[i].id);
    }
    Keys.onUpPressed: at = Math.max(0, at - 1)
    Keys.onDownPressed: at = Math.min(menu.options.length - 1, at + 1)
    Keys.onReturnPressed: choose(at)
    Keys.onEnterPressed: choose(at)
    Keys.onSpacePressed: choose(at)
    onAtChanged: list.positionViewAtIndex(at, ListView.Contain)

    Rectangle {
        id: card
        radius: 14
        color: "#1f1f1f"
        border.width: 1
        border.color: Theme.edge
        ListView {
            id: list
            anchors.fill: parent
            anchors.margins: 6
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            model: root.menu?.options ?? []
            delegate: Rectangle {
                id: option
                required property var modelData
                required property int index
                width: list.width
                height: 38
                radius: 9
                color: index === root.at ? Qt.rgba(1, 1, 1, 0.08) : "transparent"
                T { x: 12; width: parent.width - 44; anchors.verticalCenter: parent.verticalCenter; text: option.modelData.name; font.pixelSize: 13 }
                Icon { anchors.right: parent.right; anchors.rightMargin: 12; anchors.verticalCenter: parent.verticalCenter; name: "qs-check-active"; size: 14; visible: option.modelData.id === root.menu?.current }
                MouseArea {
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onPositionChanged: root.at = option.index
                    onClicked: root.choose(option.index)
                }
            }
        }
    }
}
