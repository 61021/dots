import QtQuick
import qs
import qs.components
import qs.services

// The app launcher: a field and five rows under the middle of the bar. With
// nothing typed the apps opened most come first; typing ranks by fit.
PopCard {
    id: root

    property int index: 0
    readonly property int rowH: 42
    readonly property int rows: 5

    function step(by: int): void {
        const n = Apps.results.length;
        if (n === 0) return;
        index = (index + by + n) % n;
        list.positionViewAtIndex(index, ListView.Contain);
    }
    function accept(): void {
        const e = Apps.results[index];
        if (!e) return;
        Ui.close();
        Apps.launch(e);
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
                Apps.query = text;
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
        model: Apps.results

        delegate: Rectangle {
            id: row
            required property var modelData
            required property int index
            readonly property bool picked: index === root.index

            width: list.width
            height: root.rowH
            radius: 8
            color: picked ? Qt.rgba(1, 1, 1, 0.08) : "transparent"

            Icon {
                x: 12
                anchors.verticalCenter: parent.verticalCenter
                size: 22
                path: Apps.icon(row.modelData)
            }
            T {
                x: 46
                width: parent.width - 58
                anchors.verticalCenter: parent.verticalCenter
                text: row.modelData.name
                font.pixelSize: 14
                color: row.picked ? Theme.fgHi : Theme.fg0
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
        visible: Apps.results.length === 0
        text: "No app by that name"
        color: Theme.fg1
    }
}
