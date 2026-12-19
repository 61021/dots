import QtQuick
import Quickshell
import qs
import qs.components
import qs.services

// The launcher: a field and five rows under the middle of the bar. With nothing
// typed the apps opened most come first; typing ranks apps by fit, answers a sum
// and finds files, and ":" then a name finds emoji (Lookup).
PopCard {
    id: root

    property int index: 0
    readonly property int rowH: 42
    readonly property int rows: 5

    function step(by: int): void {
        const n = Lookup.items.length;
        if (n === 0) return;
        index = (index + by + n) % n;
        list.positionViewAtIndex(index, ListView.Contain);
    }
    function accept(): void {
        const item = Lookup.items[index];
        if (!item) return;
        Ui.close();
        Lookup.open(item);
    }

    width: 520
    height: 10 + field.height + 6 + list.height + 10
    radius: 18
    // Opened from the keyboard many times a day, so it shows and goes at once (Emil: no motion on keyboard actions).
    inMs: 0
    outMs: 0
    onShownChanged: {
        if (!shown) return;
        input.text = "";
        Apps.query = "";
        Lookup.query = "";
        index = 0;
        list.positionViewAtBeginning();
        input.forceActiveFocus();
    }

    Item {
        id: field
        x: 22
        y: 10
        width: parent.width - 44
        height: 38

        TextInput {
            id: input
            anchors.fill: parent
            verticalAlignment: TextInput.AlignVCenter
            color: Theme.fgHi
            selectionColor: Theme.alpha(Theme.accent, 0.3)
            font.family: Theme.font
            font.pixelSize: 15
            renderType: TextInput.NativeRendering
            clip: true
            onTextEdited: {
                Apps.query = text.trim().startsWith(":") ? "" : text;
                Lookup.query = text;
                root.index = 0;
                list.positionViewAtBeginning();
            }
            Keys.onPressed: event => {
                switch (event.key) {
                case Qt.Key_Down:
                case Qt.Key_Tab:
                    root.step(1);
                    break;
                case Qt.Key_Up:
                case Qt.Key_Backtab:
                    root.step(-1);
                    break;
                case Qt.Key_Return:
                case Qt.Key_Enter:
                    root.accept();
                    break;
                case Qt.Key_Escape:
                    if (!event.isAutoRepeat) Ui.close();
                    break;
                default:
                    return;
                }
                event.accepted = true;
            }
        }
        T {
            anchors.fill: parent
            visible: input.text === ""
            text: "What shall we open, master?"
            font.pixelSize: 15
            color: Theme.fg1
        }
    }

    ListView {
        id: list
        x: 10
        y: field.y + field.height + 6
        width: parent.width - 20
        height: root.rows * root.rowH + (root.rows - 1) * spacing
        spacing: 2
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        model: Lookup.items

        delegate: Rectangle {
            id: row
            required property var modelData
            required property int index
            readonly property bool picked: index === root.index

            width: list.width
            height: root.rowH
            radius: 8
            color: picked ? Qt.rgba(1, 1, 1, 0.08) : "transparent"

            readonly property string sub: row.modelData.sub ?? ""

            Icon {
                x: 12
                anchors.verticalCenter: parent.verticalCenter
                size: 22
                visible: row.modelData.kind !== "emoji"
                path: row.modelData.kind === "app" ? Apps.icon(row.modelData.entry)
                    : row.modelData.kind === "calc" ? Quickshell.iconPath("accessories-calculator", "application-x-executable")
                    : row.modelData.path ?? ""
            }
            Text {
                x: 12
                width: 22
                anchors.verticalCenter: parent.verticalCenter
                visible: row.modelData.kind === "emoji"
                text: row.modelData.glyph ?? ""
                font.family: "Noto Color Emoji"
                font.pixelSize: 19
                horizontalAlignment: Text.AlignHCenter
            }
            Column {
                x: 46
                width: parent.width - 58
                anchors.verticalCenter: parent.verticalCenter
                T {
                    width: parent.width
                    text: row.modelData.title
                    font.pixelSize: 14
                    color: row.picked ? Theme.fgHi : Theme.fg0
                }
                T {
                    width: parent.width
                    visible: row.sub !== ""
                    text: row.sub
                    font.pixelSize: 11
                    color: Theme.fg1
                    elide: Text.ElideMiddle
                }
            }
            MouseArea {
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                // Only a pointer that moves picks a row; one lying still over
                // the list must not take the pick from the keyboard.
                onPositionChanged: root.index = row.index
                onClicked: {
                    root.index = row.index;
                    root.accept();
                }
            }
        }
    }
    T {
        anchors.centerIn: list
        visible: Lookup.items.length === 0 && !Lookup.busy
        text: input.text.trim() === ":" ? "Type an emoji name" : "Nothing by that name"
        color: Theme.fg1
    }
}
