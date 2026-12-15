import QtQuick
import Quickshell
import Quickshell.Wayland
import qs
import qs.quick
import qs.date
import qs.services

// The surface the menus live in: everything under the bar on the monitor that
// had focus. It maps only while a menu is open; its clear part closes the menu
// on a click, and Escape folds an open submenu first, then closes. The surface
// never resizes, so a card can grow and fold smoothly inside it.
PanelWindow {
    id: win

    readonly property bool want: Ui.popup === "qs" || Ui.popup === "dm"
    property bool mapped: false
    onWantChanged: {
        if (want) {
            unmap.stop();
            mapped = true;
        } else unmap.restart();
    }
    Timer {
        id: unmap
        interval: Theme.menuOut + 30
        onTriggered: win.mapped = false
    }

    screen: Ui.screen
    visible: mapped
    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }
    exclusiveZone: 0
    color: "transparent"
    WlrLayershell.namespace: "kw-menu"
    // Overlay, not top: a fullscreen window covers the top layer, and a menu
    // opened there would hold the keyboard without being seen.
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: want ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

    MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.AllButtons
        onClicked: Ui.close()
    }

    Item {
        id: keys
        anchors.fill: parent
        focus: true
        // A held Escape folds once; it never runs on to close the whole menu.
        Keys.onEscapePressed: event => {
            if (!event.isAutoRepeat) Ui.back();
        }

        QuickSettings {
            anchors.right: parent.right
            anchors.rightMargin: 18
            y: 6
            room: win.height - 6
            shown: Ui.popup === "qs" && win.backingWindowVisible
        }
        DateMenu {
            anchors.horizontalCenter: parent.horizontalCenter
            y: 6
            shown: Ui.popup === "dm" && win.backingWindowVisible
        }
    }

    // A password field took the keyboard; hand it back when it goes.
    Connections {
        target: Net
        function onPromptChanged() {
            if (Net.prompt === "") keys.forceActiveFocus();
        }
    }
}
