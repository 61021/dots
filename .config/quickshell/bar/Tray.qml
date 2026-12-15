import QtQuick
import Quickshell
import Quickshell.Services.SystemTray
import qs
import qs.components

// Status notifier icons. Left click activates; right click opens the app's menu
// as a card under the icon (bar/TrayMenu.qml).
Row {
    spacing: 10
    leftPadding: 5
    rightPadding: 5

    Repeater {
        model: SystemTray.items

        Item {
            id: item
            required property SystemTrayItem modelData
            width: Theme.barIcon
            height: Theme.barIcon

            Icon {
                anchors.fill: parent
                path: item.modelData.icon
            }
            MouseArea {
                anchors.fill: parent
                anchors.margins: -5
                cursorShape: Qt.PointingHandCursor
                acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
                onClicked: mouse => {
                    if (mouse.button === Qt.RightButton || item.modelData.onlyMenu) {
                        if (item.modelData.hasMenu) Ui.openTray(item.modelData, item.mapToItem(null, item.width / 2, 0).x);
                        return;
                    }
                    Ui.close();
                    if (mouse.button === Qt.MiddleButton) item.modelData.secondaryActivate();
                    else item.modelData.activate();
                }
            }
            Tip {
                text: item.modelData.tooltipTitle || item.modelData.title
                block: Ui.popup === "tray"
            }
        }
    }
}
