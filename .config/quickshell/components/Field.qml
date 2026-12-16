import QtQuick
import qs

// A one-line text field for a menu: a password or a short code. Enter accepts,
// Escape cancels. `grab()` clears it and takes the keyboard; `retry()` keeps
// the text, selected, so Enter tries it again and typing replaces it.
// A password can be shown with the eye at its end.
Rectangle {
    id: root

    property alias text: input.text
    property string placeholder: ""
    property bool password: false
    property bool digits: false
    property bool busy: false
    property bool reveal: false

    signal accepted(string text)
    signal cancelled

    function grab(): void {
        input.text = "";
        reveal = false;
        Qt.callLater(input.forceActiveFocus);
    }
    function retry(): void {
        Qt.callLater(() => {
            input.forceActiveFocus();
            input.selectAll();
        });
    }

    width: parent ? parent.width : 0
    implicitHeight: 34
    height: implicitHeight
    radius: 10
    color: Theme.bg2
    border.width: 1
    border.color: input.activeFocus ? Theme.alpha(Theme.accent, 0.6) : Qt.rgba(1, 1, 1, 0.14)
    Behavior on border.color { ColorAnimation { duration: Theme.fast } }

    TextInput {
        id: input
        readonly property bool navigable: true
        anchors.fill: parent
        anchors.leftMargin: 12
        anchors.rightMargin: root.password ? 36 : 12
        verticalAlignment: TextInput.AlignVCenter
        echoMode: root.password && !root.reveal ? TextInput.Password : TextInput.Normal
        inputMethodHints: root.digits ? Qt.ImhDigitsOnly : Qt.ImhNone
        validator: root.digits ? digitsOnly : null
        color: Theme.fgHi
        selectionColor: Theme.alpha(Theme.accent, 0.3)
        font.family: Theme.font
        font.pixelSize: 13
        font.letterSpacing: root.digits ? 2 : 0
        clip: true
        enabled: !root.busy
        onAccepted: root.accepted(text)
        Keys.onEscapePressed: root.cancelled()
    }
    RegularExpressionValidator {
        id: digitsOnly
        regularExpression: /[0-9 ]{0,10}/
    }
    T {
        anchors.fill: input
        visible: input.text === ""
        text: root.placeholder
        color: Theme.fg1
    }
    IconBtn {
        anchors.right: parent.right
        anchors.rightMargin: 5
        anchors.verticalCenter: parent.verticalCenter
        visible: root.password
        navigable: false
        icon: root.reveal ? "eye-slash" : "eye"
        tip: root.reveal ? "Hide password" : "Show password"
        onClicked: {
            root.reveal = !root.reveal;
            input.forceActiveFocus();
        }
    }
}
