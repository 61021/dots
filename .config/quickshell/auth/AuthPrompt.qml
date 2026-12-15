import QtQuick
import Quickshell
import Quickshell.Wayland
import qs
import qs.components
import qs.services

// A password prompt: a card in the middle of the focused screen, over a dimmed
// desktop. Enter answers, Escape cancels; a click outside does nothing, so a
// stray click never throws a prompt away.
PanelWindow {
    id: win

    readonly property var flow: Auth.flow
    property var target: null
    property bool mapped: false
    property bool refused: false
    // The words stay through the fade out, after the request itself is gone.
    property string message: ""

    function answer(): void {
        if (flow && flow.isResponseRequired && field.text !== "") flow.submit(field.text);
    }
    function cancel(): void {
        if (flow) flow.cancelAuthenticationRequest();
    }

    onFlowChanged: {
        if (flow) {
            Ui.close();
            target = Hypr.focusedScreen();
            message = flow.message;
            refused = false;
            unmap.stop();
            mapped = true;
            field.grab();
        } else unmap.restart();
    }
    Connections {
        target: win.flow
        function onAuthenticationFailed() {
            win.refused = true;
            field.grab();
        }
    }
    Timer {
        id: unmap
        interval: Theme.menuOut + 30
        onTriggered: win.mapped = false
    }

    screen: target
    visible: mapped
    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"
    WlrLayershell.namespace: "kw-auth"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: flow ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

    Rectangle {
        anchors.fill: parent
        color: "black"
        opacity: card.shown ? 0.45 : 0
        Behavior on opacity {
            NumberAnimation { duration: card.shown ? Theme.menuIn : Theme.menuOut }
        }
        MouseArea {
            anchors.fill: parent
            acceptedButtons: Qt.AllButtons
            onWheel: wheel => wheel.accepted = true
        }
    }

    PopCard {
        id: card
        anchors.centerIn: parent
        width: 380
        height: body.height + 44
        offset: 0
        shown: win.flow !== null && win.backingWindowVisible

        Column {
            id: body
            x: 22
            y: 22
            width: parent.width - 44
            spacing: 14

            Row {
                spacing: 12
                Rectangle {
                    width: 40
                    height: 40
                    radius: 12
                    color: Theme.bg2
                    Icon {
                        anchors.centerIn: parent
                        size: 20
                        name: "lock-key"
                    }
                }
                T {
                    height: 40
                    text: "Password needed"
                    font.pixelSize: 15
                    font.styleName: "SemiBold"
                    color: Theme.fgHi
                }
            }
            T {
                width: parent.width
                text: win.message
                color: Theme.fg1
                wrapMode: Text.Wrap
                maximumLineCount: 4
                lineHeight: 1.25
            }
            Field {
                id: field
                password: !(win.flow && win.flow.responseVisible)
                placeholder: win.flow ? win.flow.inputPrompt.replace(/:\s*$/, "") : "Password"
                busy: !(win.flow && win.flow.isResponseRequired)
                onAccepted: win.answer()
                onCancelled: win.cancel()
            }
            T {
                readonly property string extra: win.flow ? win.flow.supplementaryMessage : ""
                width: parent.width
                visible: text !== ""
                text: extra !== "" ? extra : win.refused ? "That password did not work. Try again." : ""
                color: extra === "" || (win.flow && win.flow.supplementaryIsError) ? Theme.error : Theme.fg1
                font.pixelSize: 12
                wrapMode: Text.Wrap
            }
            Row {
                width: parent.width
                spacing: 8
                Btn {
                    width: (parent.width - 8) / 2
                    height: 36
                    radius: 12
                    base: Theme.bg2
                    onClicked: win.cancel()
                    T {
                        anchors.centerIn: parent
                        text: "Cancel"
                    }
                }
                Btn {
                    width: (parent.width - 8) / 2
                    height: 36
                    radius: 12
                    base: Theme.accent
                    hoverTint: Qt.rgba(0, 0, 0, 0.08)
                    pressTint: Qt.rgba(0, 0, 0, 0.16)
                    opacity: field.text !== "" && !field.busy ? 1 : 0.5
                    onClicked: win.answer()
                    T {
                        anchors.centerIn: parent
                        text: "Allow"
                        color: Theme.bg0
                        font.styleName: "SemiBold"
                    }
                }
            }
        }
    }
}
