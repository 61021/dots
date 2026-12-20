import QtQuick
import qs
import qs.components
import qs.services

PopCard {
    id: root
    width: Math.min(810, parent.width - 32)
    height: Math.min(676, parent.height - 32)
    color: Theme.bg0
    readonly property string page: Center.page
    onPageChanged: detail.contentY = 0
    onShownChanged: if (shown) detail.contentY = 0
    // Wi-Fi and Bluetooth scan, and VPN asks for its code, while Ui.view names them (Hooks.qml, VpnMenu).
    readonly property string scanView: shown && ["wifi", "bt", "vpn"].includes(page) ? page : ""
    onScanViewChanged: if (shown) Ui.view = scanView
    readonly property var icons: ["qs-wifi", "bt-bluetooth", "speaker-high", "monitor", "shield-check"]

    T {
        x: 26; y: 23
        text: "Settings"
        font.pixelSize: 18
        font.styleName: "SemiBold"
        color: Theme.fgHi
    }
    Rectangle {
        x: 219; y: 18; width: 1; height: parent.height - 36
        color: Theme.edge
    }
    Scroller {
        x: 14; y: 65
        width: 192
        cap: root.height - 82
        Column {
            width: parent.width
            spacing: 3
            Repeater {
                model: Center.sections
                delegate: Btn {
                    id: tab
                    required property int index
                    required property string modelData
                    readonly property bool selected: modelData === root.page
                    width: parent.width
                    height: 38
                    radius: 10
                    base: selected ? Theme.alpha(Theme.success, 0.12) : "transparent"
                    onClicked: Center.page = modelData
                    Icon { x: 12; anchors.verticalCenter: parent.verticalCenter; name: root.icons[tab.index]; size: 16 }
                    T {
                        x: 40; anchors.verticalCenter: parent.verticalCenter
                        text: Center.names[tab.modelData]
                        color: tab.selected ? Theme.success : Theme.fg0
                        font.styleName: tab.selected ? "SemiBold" : "Regular"
                    }
                }
            }
        }
    }
    T {
        x: 244; y: 22
        text: Center.names[root.page] || "Settings"
        color: Theme.fgHi
        font.pixelSize: 20
        font.styleName: "SemiBold"
    }
    IconBtn {
        anchors.right: parent.right; anchors.rightMargin: 19; y: 19
        icon: "x"; tip: "Close · Esc"
        onClicked: Ui.close()
    }
    Scroller {
        id: detail
        x: 244; y: 65
        width: root.width - x - 18
        cap: root.height - 86
        Column {
            width: parent.width - 8
            spacing: 12
            // The radio's own switch first, as the Quick settings tile has it.
            Toggle {
                visible: root.page === "wifi"
                width: parent.width
                dimmed: false
                icon: "qs-wifi"
                title: "Wi-Fi"
                on: Net.radio
                busy: Net.connecting
                sub: !Net.radio ? "Off" : Net.connecting ? "Connecting…" : Net.d.conn.ssid !== "" ? Net.d.conn.ssid : "Not connected"
                onClicked: Net.setRadio(!Net.radio)
            }
            Toggle {
                visible: root.page === "bt"
                width: parent.width
                dimmed: false
                icon: "bt-bluetooth"
                title: "Bluetooth"
                on: Bt.d.on
                busy: Bt.d.busy !== ""
                sub: Bt.d.busy !== "" ? Bt.d.act : !Bt.d.on ? "Off" : Bt.d.summary !== "" ? Bt.d.summary : "On"
                onClicked: Bt.power(!Bt.d.on)
            }
            Toggle {
                visible: root.page === "vpn"
                width: parent.width
                dimmed: false
                icon: "shield-check"
                title: "VPN"
                on: Net.vpnOn
                busy: Net.vpnState === "connecting" || Net.vpnState === "disconnecting"
                sub: Net.vpnState === "connecting" ? "Connecting…" : Net.vpnState === "disconnecting" ? "Disconnecting…" : Net.d.vpn.state === "connected" ? (Net.d.vpn.name || "On") : "Off"
                onClicked: Net.vpnClick()
            }
            Loader { width: parent.width; visible: active; active: root.shown && root.page === "wifi" && Net.radio; sourceComponent: WifiMenu { cap: root.height - 330 } }
            Loader { width: parent.width; visible: active; active: root.shown && root.page === "bt" && Bt.d.on; sourceComponent: BtMenu { cap: root.height - 190 } }
            Loader { width: parent.width; visible: active; active: root.shown && root.page === "vpn"; sourceComponent: VpnMenu {} }
            Loader { width: parent.width; visible: active; active: root.shown && root.page === "audio"; sourceComponent: AudioMenu {} }
            Loader { width: parent.width; visible: active; active: root.shown && ["audio", "display"].includes(root.page); sourceComponent: CenterPage { page: root.page } }
        }
    }
}
