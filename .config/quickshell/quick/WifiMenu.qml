import QtQuick
import qs
import qs.components
import qs.services

// Wi-Fi: the connection in use, known networks, others in range. A secured
// network asks for its password in place, under its row. `cap` is the height
// the list may take before it scrolls.
MenuCard {
    id: root

    property real cap: 250
    spacing: 4

    component Signal: Item {
        property string icon: "wifi-none"
        property bool active: false
        width: 16
        height: 16
        Icon { anchors.fill: parent; name: "wifi-track" }
        Icon { anchors.fill: parent; name: parent.icon + (parent.active ? "-active" : "") }
    }

    component Row_: Column {
        id: entry
        required property var modelData
        readonly property bool busy: Net.rowBusy(modelData.ssid)
        readonly property bool armed: Net.forget === modelData.ssid
        readonly property bool asking: Net.prompt === modelData.ssid
        width: parent ? parent.width : 0
        onHeightChanged: if (asking) flick.reveal(entry)

        Btn {
            width: parent.width
            height: 36
            radius: 10
            base: entry.armed ? Theme.alpha(Theme.error, 0.12) : entry.busy || entry.asking ? Theme.alpha(Theme.accent, 0.08) : "transparent"
            hoverTint: entry.armed ? Theme.alpha(Theme.error, 0.06) : Qt.rgba(1, 1, 1, 0.06)
            tip: entry.modelData.saved && !entry.armed ? "Right-click to forget" : ""
            onClicked: Net.rowClick(entry.modelData)
            onRightClicked: Net.rowForget(entry.modelData)
            Behavior on color { ColorAnimation { duration: Theme.fast } }

            Signal {
                id: bars
                x: 10
                anchors.verticalCenter: parent.verticalCenter
                icon: entry.modelData.icon
                active: entry.busy
            }
            T {
                anchors.left: bars.right
                anchors.leftMargin: 10
                anchors.right: tail.left
                anchors.rightMargin: 8
                anchors.verticalCenter: parent.verticalCenter
                text: entry.modelData.ssid
            }
            Row {
                id: tail
                anchors.right: parent.right
                anchors.rightMargin: 10
                anchors.verticalCenter: parent.verticalCenter
                T {
                    text: entry.armed ? "Forget?" : entry.busy ? "Connecting…" : ""
                    font.pixelSize: 11
                    color: entry.armed ? Theme.error : Theme.accent
                }
                Icon {
                    name: "lock-key"
                    size: 12
                    opacity: 0.4
                    visible: entry.modelData.sec && !entry.busy && !entry.armed
                }
            }
        }

        // Password, asked under the row it belongs to.
        Collapsible {
            open: entry.asking
            gap: 4
            onOpenChanged: if (open) {
                field.text = "";
                field.forceActiveFocus();
            }
            Column {
                width: parent.width
                spacing: 6
                bottomPadding: 6
                Rectangle {
                    x: 10
                    width: parent.width - 20
                    height: 34
                    radius: 10
                    color: Theme.bg2
                    border.width: 1
                    border.color: field.activeFocus ? Theme.alpha(Theme.accent, 0.6) : Qt.rgba(1, 1, 1, 0.14)
                    Behavior on border.color { ColorAnimation { duration: Theme.fast } }
                    TextInput {
                        id: field
                        anchors.fill: parent
                        anchors.leftMargin: 12
                        anchors.rightMargin: 12
                        verticalAlignment: TextInput.AlignVCenter
                        echoMode: TextInput.Password
                        color: Theme.fgHi
                        selectionColor: Theme.alpha(Theme.accent, 0.3)
                        font.family: Theme.font
                        font.pixelSize: 13
                        clip: true
                        enabled: !entry.busy
                        onAccepted: Net.connectPass(text)
                        Keys.onEscapePressed: Net.prompt = ""
                    }
                    T {
                        anchors.fill: field
                        visible: field.text === ""
                        text: "Password, then Enter"
                        color: Theme.fg1
                    }
                }
                T {
                    x: 12
                    width: parent.width - 24
                    visible: text !== ""
                    text: entry.busy ? "Connecting…" : Net.error
                    font.pixelSize: 11
                    color: entry.busy ? Theme.accent : Theme.error
                    wrapMode: Text.Wrap
                    elide: Text.ElideNone
                }
            }
        }
    }

    // The connection in use.
    Rectangle {
        width: parent.width
        height: 54
        radius: 12
        visible: Net.d.conn.ssid !== "" || Net.d.state === "wired"
        color: Theme.alpha(Theme.success, 0.07)
        border.width: 1
        border.color: Theme.alpha(Theme.success, 0.25)

        Signal {
            id: now
            x: 12
            anchors.verticalCenter: parent.verticalCenter
            visible: Net.d.conn.ssid !== ""
            icon: Net.d.conn.icon
            active: true
        }
        Icon {
            x: 12
            anchors.verticalCenter: parent.verticalCenter
            visible: Net.d.conn.ssid === ""
            name: "plugs-connected-active"
        }
        Column {
            x: 38
            width: parent.width - 38 - 40
            anchors.verticalCenter: parent.verticalCenter
            T {
                width: parent.width
                text: Net.d.conn.ssid !== "" ? Net.d.conn.ssid : "Wired"
                color: Theme.fgHi
                font.styleName: "SemiBold"
            }
            T {
                width: parent.width
                text: Net.d.conn.ssid !== "" ? Net.d.conn.sub : "Connected by cable"
                font.pixelSize: 11
                color: Theme.accent
                tnum: true
            }
        }
        IconBtn {
            anchors.right: parent.right
            anchors.rightMargin: 8
            anchors.verticalCenter: parent.verticalCenter
            visible: Net.d.conn.ssid !== ""
            icon: "x"
            tip: "Disconnect"
            onClicked: Net.disconnect()
        }
    }
    T {
        x: 8
        width: parent.width - 16
        visible: Net.error !== "" && Net.prompt === ""
        text: Net.error
        font.pixelSize: 11
        color: Theme.error
        wrapMode: Text.Wrap
        elide: Text.ElideNone
    }

    MenuRow {
        visible: !Net.radio
        icon: "qs-wifi"
        label: "Turn on Wi-Fi"
        onClicked: Net.setRadio(true)
    }

    Scroller {
        id: flick
        cap: root.cap
        visible: Net.radio

        Column {
            id: rows
            width: flick.width

            T {
                visible: Net.list.known.length > 0
                leftPadding: 6
                topPadding: 8
                bottomPadding: 4
                text: "Known networks"
                font.pixelSize: 11
                font.styleName: "SemiBold"
                font.letterSpacing: 0.3
                color: Theme.fg1
            }
            Repeater {
                model: Net.list.known
                Row_ {}
            }
            T {
                visible: Net.list.others.length > 0
                leftPadding: 6
                topPadding: 8
                bottomPadding: 4
                text: "Other networks"
                font.pixelSize: 11
                font.styleName: "SemiBold"
                font.letterSpacing: 0.3
                color: Theme.fg1
            }
            Repeater {
                model: Net.list.others
                Row_ {}
            }
            T {
                visible: Net.list.others.length === 0
                width: parent.width
                leftPadding: 8
                topPadding: 6
                bottomPadding: 8
                text: Net.d.scanning ? "Looking for networks…" : "No other networks in range"
                font.pixelSize: 12
                color: Theme.fg1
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
            label: "Wi-Fi settings"
            onClicked: Net.settings()
        }
        Row {
            id: tools
            anchors.right: parent.right
            anchors.rightMargin: 6
            anchors.verticalCenter: parent.verticalCenter
            spacing: 6
            T {
                anchors.verticalCenter: parent.verticalCenter
                text: Net.d.scanning && Net.radio ? "Scanning…" : ""
                font.pixelSize: 11
                color: Theme.fg1
            }
            IconBtn {
                visible: Net.radio
                icon: "arrows-clockwise"
                pulse: Net.d.scanning
                tip: "Scan again"
                onClicked: Net.rescan()
            }
        }
    }
}
