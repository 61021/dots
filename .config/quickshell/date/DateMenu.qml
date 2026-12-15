import QtQuick
import Quickshell
import qs
import qs.components
import qs.services

// The date menu under the clock: now playing and the notification list with
// its switch on the left, the month on the right. While it is open, new
// notifications land in the list instead of a banner over it. A click on one
// runs its app's default action (open the chat, focus the window) and clears
// it; the cross only clears it.
PopCard {
    id: root

    readonly property real bodyH: Math.max(cal.implicitHeight, 348)

    width: 14 + 340 + 14 + 1 + 14 + cal.width + 14
    height: bodyH + 28
    onShownChanged: if (shown) cal.reset()

    // Left: media, notifications, footer.
    Item {
        id: left
        x: 14
        y: 14
        width: 340
        height: root.bodyH

        Collapsible {
            id: media
            open: card.has
            gap: 0
            Item {
                width: parent.width
                height: card.height + 10
                Media { id: card }
            }
        }

        Item {
            id: empty
            anchors.top: media.bottom
            anchors.bottom: foot.top
            width: parent.width
            opacity: Notifs.hist.length === 0 ? 1 : 0
            visible: opacity > 0
            Behavior on opacity { NumberAnimation { duration: Theme.fast } }
            Column {
                anchors.centerIn: parent
                spacing: 10
                Icon {
                    anchors.horizontalCenter: parent.horizontalCenter
                    name: Notifs.paused ? "bell-slash" : "bell"
                    size: 36
                    opacity: 0.3
                }
                T {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: Notifs.paused ? "Notifications are paused" : "No notifications"
                    color: Theme.fg1
                }
            }
        }

        ListView {
            id: list
            anchors.top: media.bottom
            anchors.bottom: foot.top
            anchors.bottomMargin: 10
            width: parent.width
            spacing: 6
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            model: ScriptModel {
                values: Notifs.hist
                objectProp: "key"
            }

            delegate: Btn {
                id: note
                required property var modelData
                // A card outlives its notification for the length of its fade.
                readonly property var first: modelData.entries.length > 0 ? modelData.entries[0] : null
                readonly property string app: first ? first.app : ""
                readonly property string summary: first ? first.summary : ""
                readonly property string body: first ? first.body : ""
                readonly property double at: first ? first.at : 0
                width: list.width - (list.contentHeight > list.height ? 8 : 0)
                height: body.implicitHeight + 19
                radius: 14
                base: hovered ? Theme.bg2 : Theme.bg1
                hoverTint: "transparent"
                pressTint: Qt.rgba(1, 1, 1, 0.04)
                border.width: 1
                border.color: hovered ? Qt.rgba(1, 1, 1, 0.14) : Theme.borderSoft
                onClicked: Notifs.activateGroup(modelData)
                Behavior on color { ColorAnimation { duration: Theme.fast } }

                Column {
                    id: body
                    x: 12
                    y: 9
                    width: parent.width - 24
                    spacing: 2
                    Item {
                        width: parent.width
                        height: 15
                        T {
                            anchors.left: parent.left
                            anchors.right: age.left
                            anchors.rightMargin: 6
                            text: note.modelData.entries.length > 1 ? note.app + " (" + note.modelData.entries.length + ")" : note.app
                            font.pixelSize: 11
                            font.styleName: "SemiBold"
                            color: Theme.fg1
                        }
                        T {
                            id: age
                            anchors.right: close.left
                            anchors.rightMargin: 6
                            text: Notifs.age(note.at)
                            font.pixelSize: 11
                            color: Theme.fg1
                            tnum: true
                        }
                        IconBtn {
                            id: close
                            anchors.right: parent.right
                            anchors.rightMargin: -6
                            anchors.verticalCenter: parent.verticalCenter
                            icon: "x"
                            navigable: false
                            opacity: note.hovered ? 1 : 0
                            visible: opacity > 0
                            tip: "Clear"
                            onClicked: Notifs.dismissGroup(note.modelData)
                            Behavior on opacity { NumberAnimation { duration: Theme.fast } }
                        }
                    }
                    T {
                        width: parent.width
                        text: note.summary
                        color: Theme.fgHi
                        font.styleName: "SemiBold"
                    }
                    T {
                        width: parent.width
                        visible: note.body !== ""
                        text: note.body
                        font.pixelSize: 12
                        color: Theme.fg1
                        wrapMode: Text.Wrap
                        maximumLineCount: 2
                    }
                }
            }

            add: Transition {
                NumberAnimation { property: "opacity"; from: 0; to: 1; duration: Theme.fast }
            }
            remove: Transition {
                NumberAnimation { property: "opacity"; to: 0; duration: 110 }
            }
            displaced: Transition {
                NumberAnimation { property: "y"; duration: Theme.expand; easing.type: Easing.BezierSpline; easing.bezierCurve: Theme.out }
                NumberAnimation { property: "opacity"; to: 1; duration: Theme.fast }
            }

            Rectangle {
                parent: list
                visible: list.contentHeight > list.height + 1
                anchors.right: parent.right
                y: list.visibleArea.yPosition * list.height
                width: 4
                height: Math.max(24, list.visibleArea.heightRatio * list.height)
                radius: 2
                color: Qt.rgba(1, 1, 1, 0.16)
            }
        }

        Item {
            id: foot
            anchors.bottom: parent.bottom
            width: parent.width
            height: 44
            Rectangle { width: parent.width; height: 1; color: Theme.borderSoft }
            Column {
                x: 4
                anchors.verticalCenter: parent.verticalCenter
                anchors.verticalCenterOffset: 5
                T { text: "Notifications"; color: Theme.fgHi; font.styleName: "SemiBold" }
                T {
                    text: Notifs.paused ? "Paused: no banners, the list still fills" : "Showing"
                    font.pixelSize: 11
                    color: Theme.fg1
                }
            }
            Row {
                anchors.right: parent.right
                anchors.rightMargin: 2
                anchors.verticalCenter: parent.verticalCenter
                anchors.verticalCenterOffset: 5
                spacing: 10
                Btn {
                    anchors.verticalCenter: parent.verticalCenter
                    width: clearLabel.implicitWidth + 24
                    height: 26
                    radius: 10
                    visible: opacity > 0
                    opacity: Notifs.hist.length > 0 ? 1 : 0
                    base: hovered ? Theme.bg2 : Theme.bg1
                    hoverTint: "transparent"
                    border.width: 1
                    border.color: Theme.borderSoft
                    onClicked: Notifs.clear()
                    Behavior on opacity { NumberAnimation { duration: Theme.fast } }
                    Behavior on color { ColorAnimation { duration: Theme.fast } }
                    T { id: clearLabel; anchors.centerIn: parent; text: "Clear"; font.pixelSize: 12 }
                }
                Switch {
                    anchors.verticalCenter: parent.verticalCenter
                    on: !Notifs.paused
                    onToggled: Notifs.togglePaused()
                }
            }
        }
    }

    Rectangle {
        x: 14 + 340 + 14
        y: 14
        width: 1
        height: root.bodyH
        color: Theme.borderSoft
    }

    Calendar {
        id: cal
        x: 14 + 340 + 14 + 1 + 14
        y: 14
    }
}
