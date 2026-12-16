import QtQuick
import qs
import qs.components
import qs.services

// External drives: the row opens the drive in the file manager, the button ejects it.
MenuCard {
    Repeater {
        model: Sys.drives
        Item {
            id: row
            required property var modelData
            readonly property bool acting: Vars.driveAct.disk === modelData.disk
            width: parent.width
            height: 48

            Btn {
                anchors.left: parent.left
                anchors.right: eject.left
                anchors.rightMargin: 6
                height: parent.height
                radius: 8
                onClicked: Sys.openDrive(row.modelData)

                Rectangle {
                    id: tile
                    x: 10
                    anchors.verticalCenter: parent.verticalCenter
                    width: 34
                    height: 34
                    radius: 10
                    color: Theme.bg1
                    border.width: 1
                    border.color: Theme.borderSoft
                    Icon { anchors.centerIn: parent; name: "hard-drive"; size: 18 }
                }
                Column {
                    anchors.left: tile.right
                    anchors.leftMargin: 12
                    anchors.right: parent.right
                    anchors.rightMargin: 8
                    anchors.verticalCenter: parent.verticalCenter
                    T { width: parent.width; text: row.modelData.name }
                    T {
                        width: parent.width
                        text: row.acting ? Vars.driveAct.text : row.modelData.sub
                        font.pixelSize: 11
                        color: row.acting ? Theme.fgHi : Theme.fg1
                    }
                }
            }
            IconBtn {
                id: eject
                anchors.right: parent.right
                anchors.rightMargin: 6
                anchors.verticalCenter: parent.verticalCenter
                icon: "eject"
                tip: "Eject " + row.modelData.name
                onClicked: Sys.ejectDrive(row.modelData)
            }
        }
    }
}
