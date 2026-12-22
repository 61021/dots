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
        // Three bars rising from the speaker, centred on its middle; the last one lights only at 100%.
        Item {
            anchors.verticalCenter: parent.verticalCenter
            implicitWidth: vol.implicitWidth
            implicitHeight: vol.implicitHeight
            Row {
                id: vol
                property real level: Audio.muted ? 0 : Audio.percent
                // Each glyph's ink right edge and vertical middle in its 16px box (measured): the bars
                // keep 3px of air after the ink and centre on it, whatever the glyph's own padding.
                readonly property var ink: ({ "speaker-simple-none": [10.5, 8], "speaker-simple-x": [16, 8], "headset": [14.5, 8.5] })[spk.name.replace("-alert", "")] ?? [spk.width, spk.height / 2]
                spacing: ink[0] + 3 - spk.width
                Icon { id: spk; name: Audio.muted || !Audio.sink ? "speaker-simple-x-alert" : (Audio.onHeadphones ? "headset" : "speaker-simple-none") + (Audio.silent ? "-alert" : ""); anchors.verticalCenter: parent.verticalCenter }
                Row {
                    spacing: 2
                    height: spk.height
                    Repeater {
                    model: 3
                    Rectangle {
                        required property int index
                        y: Math.round((vol.ink[1] - height / 2) * 2) / 2
                        width: 1
                        height: 4 + index * 2
                        radius: 0.5
                        color: (index < 2 ? vol.level > index * 50 : vol.level >= 100) ? Theme.fg0 : Qt.rgba(1, 1, 1, 0.18)
                        Behavior on color { ColorAnimation { duration: Theme.fast } }
                    }
                    }
                }
            }
            Tip { text: Audio.muted ? "Muted" : "Volume " + Audio.percent + "%"; block: root.pressed || root.lit }
        }
        // The battery as a gauge like the volume bars: an outline filled to the charge (no tip), tinted
        // green when full (at the charge cap) and while charging, amber or red when low; the number lives in the tooltip.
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
                Rectangle {
                    x: 2; y: 2; height: 6; radius: 0.5
                    width: 15.5 * Power.fill
                    color: Power.fill >= 1 ? Theme.success : root.tint(Power.level)
                    Behavior on color { ColorAnimation { duration: Theme.fast } }
                }
            }
            Tip {
                text: Power.present ? "Battery " + Power.percent + "%" + (Power.status ? ", " + Power.status.toLowerCase() : "") + (Power.time ? ", " + Power.time : "") : Power.status
                block: root.pressed || root.lit
            }
        }
    }
}
