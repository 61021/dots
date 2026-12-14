import QtQuick
import Quickshell
import Quickshell.Services.SystemTray
import qs
import qs.components

// Status notifier icons. Left click activates, right click opens the app's menu.
Row {
    spacing: 8
    leftPadding: 4
    rightPadding: 4

    Repeater {
        model: SystemTray.items

        Item {
            id: item
            required property SystemTrayItem modelData
            width: 16
            height: 16

            Icon {
                anchors.fill: parent
                path: item.modelData.icon
            }
            QsMenuAnchor {
                id: menu
                menu: item.modelData.menu
                anchor.item: item
                anchor.edges: Edges.Bottom
                anchor.gravity: Edges.Bottom
            }
            MouseArea {
                anchors.fill: parent
                anchors.margins: -4
                cursorShape: Qt.PointingHandCursor
                acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
                onClicked: mouse => {
                    Ui.close();
                    if (mouse.button === Qt.RightButton || item.modelData.onlyMenu) {
                        if (item.modelData.hasMenu) menu.open();
                    } else if (mouse.button === Qt.MiddleButton) item.modelData.secondaryActivate();
                    else item.modelData.activate();
                }
            }
            Tip {
                text: item.modelData.tooltipTitle || item.modelData.title
            }
        }
    }
}
