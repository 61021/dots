import QtQuick
import qs
import qs.components

// The screenshot toolbar: tools, colours and size, then undo, discard and save.
Rectangle {
    id: root

    required property var view

    implicitWidth: row.implicitWidth + 12
    implicitHeight: 48
    radius: 16
    color: Theme.bg0
    border.width: 1
    border.color: Theme.edge

    MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.AllButtons
        onWheel: wheel => root.view.resize(wheel.angleDelta.y)
    }

    component Tool: Btn {
        property string icon: ""
        width: 36
        height: 36
        radius: 10
        navigable: false
        Icon {
            anchors.centerIn: parent
            name: parent.icon
            size: 18
        }
    }
    component Gap: Item {
        width: 13
        height: 36
        Rectangle {
            anchors.centerIn: parent
            width: 1
            height: 20
            color: Theme.edge
        }
    }

    Row {
        id: row
        anchors.centerIn: parent

        Item {
            width: tools.width
            height: 36
            // The held tool's ground slides between the buttons.
            Rectangle {
                x: root.view.tools.findIndex(t => t.id === root.view.tool) * 38
                width: 36
                height: 36
                radius: 10
                color: Qt.rgba(1, 1, 1, 0.16)
                Behavior on x {
                    NumberAnimation { duration: 180; easing.type: Easing.BezierSpline; easing.bezierCurve: Theme.out }
                }
            }
            Row {
                id: tools
                spacing: 2
                Repeater {
                    model: root.view.tools
                    Tool {
                        required property var modelData
                        icon: "shot-" + modelData.id
                        tip: modelData.name + " (" + modelData.key + ")"
                        onClicked: root.view.pick(modelData.id)
                    }
                }
            }
        }
        Gap {}
        Row {
            Repeater {
                model: root.view.colors
                Btn {
                    id: swatch
                    required property color modelData
                    required property int index
                    readonly property bool held: root.view.ink === index
                    width: 26
                    height: 36
                    navigable: false
                    hoverTint: "transparent"
                    pressTint: "transparent"
                    onClicked: root.view.ink = index
                    Rectangle {
                        anchors.centerIn: parent
                        width: 16
                        height: 16
                        radius: 8
                        color: swatch.modelData
                        border.width: 1
                        border.color: Theme.borderHard
                        scale: swatch.held ? 1 : swatch.hovered ? 0.9 : 0.75
                        Behavior on scale {
                            NumberAnimation { duration: Theme.fast; easing.type: Easing.BezierSpline; easing.bezierCurve: Theme.out }
                        }
                    }
                    Rectangle {
                        anchors.centerIn: parent
                        width: 22
                        height: 22
                        radius: 11
                        color: "transparent"
                        border.width: 1.5
                        border.color: Theme.fgHi
                        opacity: swatch.held ? 1 : 0
                        Behavior on opacity {
                            NumberAnimation { duration: Theme.fast }
                        }
                    }
                }
            }
        }
        Btn {
            width: 36
            height: 36
            radius: 10
            navigable: false
            tip: "Size (scroll)"
            onClicked: root.view.size = (root.view.size + 1) % 3
            Rectangle {
                anchors.centerIn: parent
                width: [5, 9, 14][root.view.size]
                height: width
                radius: width / 2
                color: Theme.fg0
                Behavior on width {
                    NumberAnimation { duration: Theme.fast; easing.type: Easing.BezierSpline; easing.bezierCurve: Theme.out }
                }
            }
        }
        Gap {}
        Tool {
            icon: "shot-undo"
            tip: "Undo (Ctrl+Z)"
            opacity: root.view.marks.length ? 1 : 0.35
            onClicked: root.view.undo()
        }
        Tool {
            icon: "shot-x"
            tip: "Discard (Esc)"
            onClicked: root.view.cancelled()
        }
        Item { width: 4; height: 36 }
        Tool {
            icon: "shot-save"
            base: Theme.accent
            hoverTint: Qt.rgba(0, 0, 0, 0.08)
            pressTint: Qt.rgba(0, 0, 0, 0.16)
            tip: "Copy and save (Enter)"
            onClicked: root.view.save()
        }
    }
}
