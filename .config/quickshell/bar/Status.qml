import QtQuick
import qs
import qs.components
import qs.services

// GNOME's system menu button: every status icon in one button that opens Quick
// settings (lit while open). Scroll changes the volume, middle-click mutes,
// right-click opens the mixer. Volume and battery show their numbers; other glyphs keep theirs in tooltips.
Btn {
    id: root

    // The bar's right end: flat on the divider, rounded into the card's corner.
    implicitWidth: row.implicitWidth + 24
    implicitHeight: 34
    radius: 11
    topLeftRadius: 0
    bottomLeftRadius: 0
    lit: Ui.popup === "qs"
    wheelEnabled: true
    onClicked: Ui.toggle("qs")
    onMiddleClicked: Audio.toggleMute()
    onRightClicked: Audio.mixer()
    onWheel: steps => Audio.step(steps * 0.05)

    function tint(level: string): color {
        return level === "charging" ? Theme.success : level === "critical" ? Theme.error : level === "low" ? Theme.warning : Theme.fg0;
    }

    Rectangle {
        width: 1
        height: parent.height
        color: Theme.edge
    }

    Row {
        id: row
        anchors.centerIn: parent
        spacing: 12

        // Every connected Bluetooth device and external drive.
        Row {
            spacing: 10
            visible: Bt.d.devs.length + Sys.drives.length > 0
            Repeater {
                model: Bt.d.devs
                Item {
                    id: dev
                    required property var modelData
                    implicitWidth: pair.implicitWidth
                    implicitHeight: pair.implicitHeight
                    Row {
                        id: pair
                        spacing: 6
                        Icon { name: "bt-" + dev.modelData.icon; anchors.verticalCenter: parent.verticalCenter }
                        T {
                            visible: dev.modelData.bat >= 0
                            text: dev.modelData.bat + "%"
                            color: root.tint(dev.modelData.state)
                            font.styleName: "Medium"
                            font.letterSpacing: 0.2
                            tnum: true
                        }
                    }
                    Tip { text: dev.modelData.bat >= 0 ? dev.modelData.name + ", " + dev.modelData.bat + "%" : dev.modelData.name; block: root.pressed || root.lit }
                }
            }
            Repeater {
                model: Sys.drives
                Icon {
                    required property var modelData
                    name: "hard-drive"
                    Tip { text: modelData.name + ", " + modelData.sub; block: root.pressed || root.lit }
                }
            }
        }
        // WARP, only while it is on or on its way; faint until it connects.
        Icon {
            name: "cloud-check"
            visible: ["connected", "connecting", "disconnecting"].includes(Sys.warp)
            opacity: Sys.warp === "connected" ? 1 : 0.45
            Behavior on opacity { NumberAnimation { duration: Theme.fast } }
            Tip { text: Sys.warp === "connected" ? "WARP on" : Sys.warp === "connecting" ? "WARP connecting…" : "WARP disconnecting…"; block: root.pressed || root.lit }
        }
        Icon {
            name: "shield-check"
            visible: Net.vpnOn || Net.vpnState === "connecting" || Net.vpnState === "disconnecting"
            opacity: Net.vpnOn ? 1 : 0.45
            Behavior on opacity { NumberAnimation { duration: Theme.fast } }
            Tip { text: Net.vpnOn ? "VPN on" + (Net.d.vpn.name ? ", " + Net.d.vpn.name : "") : Net.vpnState === "connecting" ? "VPN connecting…" : "VPN disconnecting…"; block: root.pressed || root.lit }
        }
        Icon {
            path: Net.d.icon
            Tip { text: Net.d.tip; block: root.pressed || root.lit }
        }
        // The level as a number, like the battery beside it: the glyph alone can't say how loud.
        Row {
            spacing: 6
            Icon { name: Audio.icon; anchors.verticalCenter: parent.verticalCenter }
            T {
                visible: !Audio.muted
                text: Audio.percent + "%"
                font.styleName: "Medium"
                font.letterSpacing: 0.2
                tnum: true
            }
        }
        Row {
            spacing: 6
            Icon { name: Power.icon; anchors.verticalCenter: parent.verticalCenter }
            T {
                text: Power.label
                color: root.tint(Power.level)
                font.styleName: "Medium"
                font.letterSpacing: 0.2
                tnum: true
                Behavior on color { ColorAnimation { duration: Theme.fast } }
            }
        }
    }
}
