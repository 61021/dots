import QtQuick
import qs
import qs.components
import qs.services

Column {
    id: root
    width: parent ? parent.width : 0
    spacing: 26

    component Signal: Item {
        property string icon
        property bool lit
        width: 18; height: 18
        Icon { size: 18; name: "wifi-track" }
        Icon { size: 18; name: parent.icon + (parent.lit ? "-active" : "") }
    }
    component Network: Column {
        id: net
        required property var modelData
        readonly property bool isRow: true
        readonly property bool busy: Net.rowBusy(modelData.ssid)
        readonly property bool asking: Net.prompt === modelData.ssid && !busy
        readonly property var ends: line.ends
        width: parent ? parent.width : 0
        SRow {
            id: line
            label: net.modelData.ssid
            sub: net.busy ? "Connecting" : ""
            clickable: true
            busy: net.busy
            onClicked: Net.rowClick(net.modelData)
            Icon { anchors.verticalCenter: parent.verticalCenter; name: "lock-key"; size: 14; opacity: 0.5; visible: net.modelData.sec }
            Signal { anchors.verticalCenter: parent.verticalCenter; icon: net.modelData.icon; lit: net.busy }
            topLeftRadius: net.head ? 14 : 0
            topRightRadius: net.head ? 14 : 0
            bottomLeftRadius: net.foot && !net.asking ? 14 : 0
            bottomRightRadius: net.foot && !net.asking ? 14 : 0
        }
        property bool head: false
        property bool foot: false
        Rectangle {
            visible: net.asking
            width: parent.width
            height: secret.implicitHeight + 16
            color: Theme.bg1
            bottomLeftRadius: net.foot ? 14 : 0
            bottomRightRadius: net.foot ? 14 : 0
            onVisibleChanged: if (visible) Net.error !== "" ? pass.retry() : pass.grab()
            Column {
                id: secret
                x: 16
                width: parent.width - 32
                spacing: 8
                Row {
                    width: parent.width
                    spacing: 8
                    Field { id: pass; width: parent.width - go.width - 8; password: true; placeholder: "Password"; onAccepted: text => Net.connectPass(text); onCancelled: Net.prompt = "" }
                    SBtn { id: go; height: 34; text: "Connect"; strong: true; onClicked: Net.connectPass(pass.text) }
                }
                T { visible: text !== ""; width: parent.width; text: Net.error; font.pixelSize: 12; color: Theme.error; wrapMode: Text.Wrap; elide: Text.ElideNone }
            }
        }
    }

    SGroup {
        SwitchRow { label: "Wi-Fi"; on: Net.radio; onToggled: Net.setRadio(!Net.radio) }
        SRow {
            visible: Net.radio && Net.d.conn.ssid !== ""
            label: Net.d.conn.ssid
            sub: Net.d.conn.sub
            subColor: Theme.success
            Signal { anchors.verticalCenter: parent.verticalCenter; icon: Net.d.conn.icon; lit: true }
            SBtn { text: "Disconnect"; onClicked: Net.disconnect() }
        }
        SwitchRow {
            visible: Net.d.metered.conn !== ""
            label: "Metered network"
            sub: "Downloads and sync wait while this network is limited"
            on: Net.meteredWant !== "" ? Net.meteredWant === "yes" : Net.d.metered.on
            onToggled: Net.toggleMetered()
        }
        SRow { label: "Saved networks"; clickable: true; nav: true; onClicked: Prefs.sub = "saved" }
    }
    T { visible: text !== "" && Net.prompt === ""; x: 2; width: parent.width; text: Net.error; color: Theme.error; wrapMode: Text.Wrap; elide: Text.ElideNone }

    SGroup {
        id: known
        visible: Net.radio && Net.list.known.length > 0
        title: "Known networks"
        Repeater { model: Net.list.known; Network { required property int index; head: index === 0; foot: index === Net.list.known.length - 1 } }
    }
    SGroup {
        visible: Net.radio
        title: "Other networks"
        aside: IconBtn { width: 32; height: 32; radius: 10; icon: "arrows-clockwise"; pulse: Net.d.scanning; tip: "Scan again"; onClicked: Net.rescan() }
        Repeater { model: Net.list.others; Network { required property int index; head: index === 0; foot: index === Net.list.others.length - 1 } }
        SRow { visible: Net.list.others.length === 0; label: Net.d.scanning ? "Looking for networks" : "No other networks in range"; labelColor: Theme.fg1 }
    }
}
