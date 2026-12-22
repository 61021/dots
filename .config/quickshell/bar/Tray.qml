import QtQuick
import Quickshell
import Quickshell.Services.SystemTray
import qs
import qs.components

// One caret for every status notifier icon: it opens the tray card
// (bar/TrayMenu.qml) listing them. Hidden while no app sits in the tray.
Item {
    id: root

    readonly property bool open: Ui.popup === "tray"
    property real leftPadding: 4
    property real rightPadding: 4

    visible: SystemTray.items.values.length > 0
    implicitWidth: visible ? leftPadding + caret.width + rightPadding : 0
    implicitHeight: 16

    Icon {
        id: caret
        x: root.leftPadding
        anchors.verticalCenter: parent.verticalCenter
        name: "caret-down"
        size: 12
        rotation: root.open ? 180 : 0
        opacity: root.open || area.containsMouse ? 1 : 0.8
        Behavior on rotation { NumberAnimation { duration: root.open ? Theme.menuIn : Theme.menuOut; easing.type: Easing.OutCubic } }
        Behavior on opacity { NumberAnimation { duration: Theme.fast } }
    }
    MouseArea {
        id: area
        anchors.fill: caret
        anchors.margins: -8
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: Ui.toggle("tray")
    }
    // However it opened (click, key or IPC), the card drops from under this caret.
    Connections {
        target: Ui
        function onPopupChanged() {
            const win = root.QsWindow.window;
            if (Ui.popup === "tray" && win && win.screen === Ui.screen)
                Ui.trayX = caret.mapToItem(null, caret.width / 2, 0).x;
        }
    }
    Tip {
        anchors.fill: caret
        text: "Tray"
        block: root.open
    }
}
