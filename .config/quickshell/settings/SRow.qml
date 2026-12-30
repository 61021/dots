import QtQuick
import qs
import qs.components

// One row of a card: icon, title, a second line, and whatever sits at its right end.
Rectangle {
    id: root

    property string label: ""
    property string sub: ""
    property string value: ""
    property string icon: ""
    property string iconPath: ""
    property color labelColor: Theme.fg0
    property color subColor: Theme.fg1
    property bool clickable: false
    property bool nav: false      // leads to another page
    property bool busy: false
    property real endGap: 16
    default property alias trailing: tail.data
    signal clicked
    signal rightClicked

    readonly property bool isRow: true
    readonly property var ends: {
        let first = null, last = null;
        const kin = parent ? parent.children : [];
        for (let i = 0; i < kin.length; i++) {
            if (kin[i].isRow !== true || !kin[i].visible) continue;
            if (!first) first = kin[i];
            last = kin[i];
        }
        return [first, last];
    }
    readonly property bool first: ends[0] === root
    readonly property bool last: ends[1] === root

    width: parent ? parent.width : 0
    implicitHeight: Math.max(54, words.implicitHeight + 22)
    height: implicitHeight
    color: Theme.bg1
    topLeftRadius: first ? 14 : 0
    topRightRadius: first ? 14 : 0
    bottomLeftRadius: last ? 14 : 0
    bottomRightRadius: last ? 14 : 0
    opacity: enabled ? 1 : 0.45
    activeFocusOnTab: clickable
    Keys.onReturnPressed: if (clickable) clicked()
    Keys.onEnterPressed: if (clickable) clicked()
    Keys.onSpacePressed: if (clickable) clicked()

    HoverHandler { id: hover }
    Rectangle {
        anchors.fill: parent
        topLeftRadius: root.topLeftRadius
        topRightRadius: root.topRightRadius
        bottomLeftRadius: root.bottomLeftRadius
        bottomRightRadius: root.bottomRightRadius
        color: Qt.rgba(1, 1, 1, !root.clickable ? 0 : area.pressed ? 0.08 : hover.hovered ? 0.04 : 0)
        border.width: root.activeFocus ? 2 : 0
        border.color: Theme.alpha(Theme.accent, 0.75)
    }
    MouseArea {
        id: area
        anchors.fill: parent
        visible: root.clickable
        cursorShape: Qt.PointingHandCursor
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        onClicked: mouse => mouse.button === Qt.RightButton ? root.rightClicked() : root.clicked()
    }

    Icon {
        id: glyph
        readonly property bool has: root.icon !== "" || root.iconPath !== ""
        x: 16
        anchors.verticalCenter: parent.verticalCenter
        visible: has
        width: has ? 18 : 0
        size: 18
        name: root.icon
        path: root.iconPath
    }
    Column {
        id: words
        anchors.left: glyph.right
        anchors.leftMargin: glyph.has ? 14 : 0
        anchors.right: tail.left
        anchors.rightMargin: 14
        anchors.verticalCenter: parent.verticalCenter
        spacing: 2
        T { width: parent.width; text: root.label; font.pixelSize: 14; color: root.labelColor }
        T { width: parent.width; visible: text !== ""; text: root.sub; font.pixelSize: 12; color: root.subColor; wrapMode: Text.Wrap; elide: Text.ElideNone }
    }
    Row {
        id: tail
        anchors.right: end.left
        anchors.rightMargin: end.implicitWidth > 0 && implicitWidth > 0 ? 10 : 0
        anchors.verticalCenter: parent.verticalCenter
        spacing: 10
    }
    Row {
        id: end
        anchors.right: parent.right
        anchors.rightMargin: root.endGap
        anchors.verticalCenter: parent.verticalCenter
        spacing: 10
        T { anchors.verticalCenter: parent.verticalCenter; visible: text !== ""; text: root.value; width: Math.min(implicitWidth, root.width * 0.5); font.pixelSize: 13; color: Theme.fg1; tnum: true }
        Spinner { anchors.verticalCenter: parent.verticalCenter; visible: root.busy }
        Icon { anchors.verticalCenter: parent.verticalCenter; visible: root.nav; name: "caret-right"; size: 13; opacity: 0.6 }
    }
}
