import QtQuick
import qs
import qs.components
import qs.services

// GNOME's system menu button: every status icon in one button that opens Quick
// settings (lit while open). Scroll changes the volume, middle-click mutes,
// right-click opens the mixer. Battery shows its number, volume its bars; glyphs keep their values in tooltips.
Btn {
    id: root

    // The bar's right end: flat on the divider, rounded into the card's corner.
    implicitWidth: row.implicitWidth + 27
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
        // 15 from the divider matches the tray's room on the other side; 12 to the card's end.
        x: 15
        anchors.verticalCenter: parent.verticalCenter
        spacing: 13

        // Every connected Bluetooth device and external drive. Controllers show in the activity chip instead
        // (his ask 2026-12-20: one controller on each side was one too many).
        Row {
            id: devices
            readonly property var others: Bt.d.devs.filter(item => item.icon !== "game-controller")
            anchors.verticalCenter: parent.verticalCenter
            spacing: 10
            visible: others.length + Sys.drives.length > 0
            Repeater {
                model: devices.others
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
        // The phone, while Syncthing or KDE Connect has it; breathes while files move.
        Icon {
            id: phoneIcon
            anchors.verticalCenter: parent.verticalCenter
            name: "phone-sync"
            visible: Sys.phone.connected
            SequentialAnimation on opacity {
                running: Sys.phone.syncing && phoneIcon.visible
                loops: Animation.Infinite
                alwaysRunToEnd: true
                NumberAnimation { to: 0.4; duration: 700; easing.type: Easing.InOutSine }
                NumberAnimation { to: 1; duration: 700; easing.type: Easing.InOutSine }
            }
            Tip {
                text: Sys.phoneLine
                block: root.pressed || root.lit
            }
        }
        // WARP, only while it is on or on its way; faint until it connects.
        Icon {
            anchors.verticalCenter: parent.verticalCenter
            name: "cloud-check"
            visible: ["connected", "connecting", "disconnecting"].includes(Sys.warp)
            opacity: Sys.warp === "connected" ? 1 : 0.45
            Behavior on opacity { NumberAnimation { duration: Theme.fast } }
            Tip { text: Sys.warp === "connected" ? "WARP on" : Sys.warp === "connecting" ? "WARP connecting…" : "WARP disconnecting…"; block: root.pressed || root.lit }
        }
        Icon {
            anchors.verticalCenter: parent.verticalCenter
            name: "shield-check"
            visible: Net.vpnOn || Net.vpnState === "connecting" || Net.vpnState === "disconnecting"
            opacity: Net.vpnOn ? 1 : 0.45
            Behavior on opacity { NumberAnimation { duration: Theme.fast } }
            Tip { text: Net.vpnOn ? "VPN on" + (Net.d.vpn.name ? ", " + Net.d.vpn.name : "") : Net.vpnState === "connecting" ? "VPN connecting…" : "VPN disconnecting…"; block: root.pressed || root.lit }
        }
        WifiIcon {
            anchors.verticalCenter: parent.verticalCenter
            Tip { text: Net.joining !== "" ? "Connecting to " + Net.joining + "…" : Net.d.tip; block: root.pressed || root.lit }
        }
        Icon {
            anchors.verticalCenter: parent.verticalCenter
            name: Audio.icon
            Tip { text: Audio.muted ? "Muted" : "Volume " + Audio.percent + "%"; block: root.pressed || root.lit }
        }
        // The battery as a gauge: an outline filled to the charge (no tip), tinted
        // white, amber or red when low off the charger; the number lives in the tooltip.
        // Drawn edge to edge, unlike the padded glyphs beside it: `inset` adds the room a glyph carries.
        Item {
            readonly property real inset: Power.present ? 3.5 : 0
            anchors.verticalCenter: parent.verticalCenter
            width: Power.present ? 19.5 + inset : plug.width
            height: 16
            Icon { id: plug; visible: !Power.present; name: "plug" }
            Rectangle {
                visible: Power.present
                // Phosphor's line and tight corner, drawn wide so the charge reads finely.
                x: parent.inset; y: 3; width: 19.5; height: 10; radius: 2
                color: "transparent"; border.width: 1; border.color: Theme.fg0
                // On a charger a bolt sits in the middle: light on the empty part, dark where the fill covers it.
                Icon { visible: Power.plugged; x: 5.75; y: 1; size: 8; name: "lightning-fill" }
                Rectangle {
                    x: 1; y: 1; height: 8
                    width: 17.5 * Power.fill
                    clip: true
                    color: Power.plugged ? Theme.fg0 : root.tint(Power.level)
                    Behavior on color { ColorAnimation { duration: Theme.fast } }
                    Icon { visible: Power.plugged; x: 4.75; y: 0; size: 8; name: "lightning-fill-dark" }
                }
            }
            Tip {
                text: Power.present ? "Battery " + Power.percent + "%" + (Power.status ? ", " + Power.status.toLowerCase() : "") + (Power.time ? ", " + Power.time : "") : Power.status
                block: root.pressed || root.lit
            }
        }
    }
}
