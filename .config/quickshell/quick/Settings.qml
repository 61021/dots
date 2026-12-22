import QtQuick
import qs
import qs.components
import qs.services

PopCard {
    id: root
    width: Math.min(700, parent.width - 32)
    height: Math.min(540, parent.height - 32)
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
        x: 189; y: 18; width: 1; height: parent.height - 36
        color: Theme.edge
    }
    Scroller {
        x: 14; y: 65
        width: 162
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
        x: 212; y: 22
        text: Center.names[root.page] || "Settings"
        color: Theme.fgHi
        font.pixelSize: 20
        font.styleName: "SemiBold"
    }
    // The page's own switch, beside its name: Wi-Fi, Bluetooth and VPN have one.
    Switch {
        anchors.right: close.left; anchors.rightMargin: 14
        anchors.verticalCenter: close.verticalCenter
        // The VPN's shows once it is up or on its way: turning it on takes the code below.
        visible: ["wifi", "bt"].includes(root.page) || root.page === "vpn" && on
        on: root.page === "wifi" ? Net.radio : root.page === "bt" ? Bt.d.on : Net.vpnOn || Net.vpnState === "connecting"
        onToggled: {
            if (root.page === "wifi") Net.setRadio(!Net.radio);
            else if (root.page === "bt") Bt.power(!Bt.d.on);
            else Net.vpnStop();
        }
    }
    IconBtn {
        id: close
        anchors.right: parent.right; anchors.rightMargin: 19; y: 23
        icon: "x"; tip: "Close · Esc"
        onClicked: Ui.close()
    }
    Scroller {
        id: detail
        x: 212; y: 65
        width: root.width - x - 18
        cap: root.height - 86
        Column {
            width: parent.width - 8
            spacing: 12
            Loader { width: parent.width; visible: active; active: root.shown && root.page === "wifi"; sourceComponent: WifiMenu { page: true; cap: root.height - 226 } }
            Loader { width: parent.width; visible: active; active: root.shown && root.page === "bt"; sourceComponent: BtMenu { page: true; cap: root.height - 160 } }
            Loader { width: parent.width; visible: active; active: root.shown && root.page === "vpn"; sourceComponent: VpnMenu { page: true } }
            Loader { width: parent.width; visible: active; active: root.shown && root.page === "audio"; sourceComponent: AudioMenu { page: true } }
            Loader { width: parent.width; visible: active; active: root.shown && ["audio", "display"].includes(root.page); sourceComponent: CenterPage { page: root.page } }
        }
    }
}
