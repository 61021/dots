import QtQuick
import qs
import qs.components
import qs.services

// Bluetooth: paired devices, then what is nearby and ready to pair. Scanning
// runs only while this menu shows.
MenuCard {
    id: root

    property real cap: 320
    spacing: 4

    component Device: Btn {
        id: entry
        required property var modelData
        property bool mine: true
        readonly property bool busy: Bt.d.busy === modelData.path
        readonly property bool armed: Bt.forget === modelData.path

        width: parent ? parent.width : 0
        height: 50
        radius: 12
        base: armed ? Theme.alpha(Theme.error, 0.12) : modelData.conn ? Theme.alpha(Theme.success, 0.07) : busy ? Qt.rgba(1, 1, 1, 0.06) : "transparent"
        hoverTint: armed ? Theme.alpha(Theme.error, 0.06) : modelData.conn ? Theme.alpha(Theme.success, 0.05) : Qt.rgba(1, 1, 1, 0.06)
        tip: mine && !armed ? "Right-click to forget" : ""
        onClicked: Bt.rowClick(modelData, mine)
        onRightClicked: if (mine) Bt.rowForget(modelData)
        Behavior on color { ColorAnimation { duration: Theme.fast } }

        Rectangle {
            id: tile
            x: 8
            anchors.verticalCenter: parent.verticalCenter
            width: 34
            height: 34
            radius: 10
            readonly property bool lit: entry.modelData.conn || entry.busy
            color: lit ? Theme.alpha(Theme.success, 0.12) : Theme.bg1
            border.width: 1
            border.color: lit ? Theme.alpha(Theme.success, 0.25) : Theme.borderSoft
            Behavior on color { ColorAnimation { duration: Theme.fast } }
            Icon {
                anchors.centerIn: parent
                name: "bt-" + entry.modelData.icon + (entry.modelData.conn ? "-active" : "")
                size: 18
            }
        }
        Column {
            anchors.left: tile.right
            anchors.leftMargin: 12
            anchors.right: battery.left
            anchors.rightMargin: 8
            anchors.verticalCenter: parent.verticalCenter
            T { width: parent.width; text: entry.modelData.name }
            T {
                width: parent.width
                text: entry.armed ? "Forget this device?" : entry.busy ? Bt.d.act : entry.modelData.sub
                font.pixelSize: 11
                color: entry.armed ? Theme.error : entry.busy ? Theme.fgHi : entry.modelData.conn ? Theme.success : Theme.fg1
                SequentialAnimation on opacity {
                    running: entry.busy && !entry.armed
                    loops: Animation.Infinite
                    alwaysRunToEnd: true
                    NumberAnimation { to: 0.35; duration: 700; easing.type: Easing.InOutSine }
                    NumberAnimation { to: 1; duration: 700; easing.type: Easing.InOutSine }
                }
            }
        }
        Row {
            id: battery
            anchors.right: parent.right
            anchors.rightMargin: 10
            anchors.verticalCenter: parent.verticalCenter
            spacing: 5
            visible: entry.modelData.bat >= 0
            Rectangle {
                anchors.verticalCenter: parent.verticalCenter
                width: 18
                height: 6
                radius: 3
                color: Qt.rgba(1, 1, 1, 0.12)
                Rectangle {
                    width: Math.max(3, Math.round(entry.modelData.bat * 0.18))
                    height: 6
                    radius: 3
                    color: entry.modelData.bat <= 20 ? Theme.error : Theme.success
                }
            }
            T {
                text: entry.modelData.bat + "%"
                font.pixelSize: 11
                color: Theme.fg1
                tnum: true
            }
        }
    }

    T {
        x: 8
        width: parent.width - 16
        visible: Bt.d.err !== ""
        text: Bt.d.err
        font.pixelSize: 11
        color: Theme.error
        wrapMode: Text.Wrap
        elide: Text.ElideNone
    }
    MenuRow {
        visible: !Bt.d.on
        icon: "bt-bluetooth"
        label: "Turn on Bluetooth"
        onClicked: Bt.power(true)
    }

    Scroller {
        id: flick
        cap: root.cap
        visible: Bt.d.on

        Column {
            id: rows
            width: flick.width
            spacing: 2

            T {
                visible: Bt.list.mine.length > 0
                leftPadding: 6
                topPadding: 8
                bottomPadding: 4
                text: "My devices"
                font.pixelSize: 11
                font.styleName: "SemiBold"
                font.letterSpacing: 0.3
                color: Theme.fg1
            }
            Repeater {
                model: Bt.list.mine
                Device { mine: true }
            }
            T {
                visible: Bt.list.nearby.length > 0
                leftPadding: 6
                topPadding: 8
                bottomPadding: 4
                text: "Nearby"
                font.pixelSize: 11
                font.styleName: "SemiBold"
                font.letterSpacing: 0.3
                color: Theme.fg1
            }
            Repeater {
                model: Bt.list.nearby
                Device { mine: false }
            }
            T {
                visible: Bt.list.nearby.length === 0
                width: parent.width
                leftPadding: 8
                rightPadding: 8
                topPadding: 6
                bottomPadding: 8
                text: Bt.d.scanning ? "Looking for devices. Put yours in pairing mode." : "Nothing new nearby. Put your device in pairing mode, then search again."
                font.pixelSize: 12
                color: Theme.fg1
                wrapMode: Text.Wrap
                elide: Text.ElideNone
            }
        }
    }

    Sep {}
    Item {
        width: parent.width
        height: 36
        MenuRow {
            width: parent.width - tools.width - 12
            icon: "gear-six"
            label: "Bluetooth settings"
            onClicked: Bt.settings()
        }
        Row {
            id: tools
            anchors.right: parent.right
            anchors.rightMargin: 6
            anchors.verticalCenter: parent.verticalCenter
            spacing: 6
            T {
                anchors.verticalCenter: parent.verticalCenter
                text: Bt.d.scanning ? "Searching…" : ""
                font.pixelSize: 11
                color: Theme.fg1
            }
            IconBtn {
                visible: Bt.d.on
                icon: "arrows-clockwise"
                pulse: Bt.d.scanning
                tip: "Search again"
                onClicked: Bt.rescan()
            }
        }
    }
}
