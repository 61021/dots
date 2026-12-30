import QtQuick
import qs
import qs.components
import qs.services

Column {
    id: root
    width: parent ? parent.width : 0
    spacing: 26
    readonly property bool busy: Net.vpnState === "connecting"
    property bool asking: false
    function send(): void { Net.vpnConnect(code.text.replace(/ /g, ""), pass.text); }
    Connections {
        target: Net
        function onVpnOnChanged() { if (Net.vpnOn) root.asking = false; }
        function onVpnErrorChanged() { if (Net.vpnError !== "" && root.asking) code.grab(); }
    }

    SGroup {
        title: "Connection"
        SRow { label: "Wired"; icon: "cable"; value: Net.d.state === "wired" ? "Connected" : "Cable unplugged" }
        SRow { label: "Wi-Fi"; icon: "qs-wifi"; value: !Net.radio ? "Off" : Net.d.conn.ssid || "Not connected"; clickable: true; nav: true; onClicked: Prefs.go("wifi", "") }
    }
    SGroup {
        title: "VPN"
        SwitchRow {
            label: "dev2-uat"
            sub: root.busy ? "Connecting" : Net.vpnOn ? "Connected" : "Asks for the code from your authenticator"
            subColor: Net.vpnOn ? Theme.success : Theme.fg1
            busy: root.busy
            on: Net.vpnOn || root.busy || root.asking
            onToggled: {
                if (Net.vpnOn || root.busy) Net.vpnStop();
                else if (root.asking) root.asking = false;
                else {
                    root.asking = true;
                    Net.vpnAsk();
                    pass.text = "";
                    code.grab();
                }
            }
        }
        Rectangle {
            readonly property bool isRow: true
            visible: root.asking && !root.busy && !Net.vpnOn
            width: parent.width
            height: fields.implicitHeight + 28
            color: Theme.bg1
            Column {
                id: fields
                x: 16; y: 14
                width: parent.width - 32
                spacing: 8
                Field { id: code; digits: true; placeholder: "Authenticator code"; onAccepted: root.send(); onCancelled: root.asking = false }
                Field { id: pass; visible: Net.vpnNeedsPassword; password: true; placeholder: Net.vpnError !== "" ? "Password, only if it changed" : "VPN password"; onAccepted: root.send(); onCancelled: root.asking = false }
                T { visible: text !== ""; width: parent.width; text: Net.vpnError; font.pixelSize: 12; color: Theme.error; wrapMode: Text.Wrap; elide: Text.ElideNone }
                SBtn { text: "Connect"; strong: true; onClicked: root.send() }
            }
        }
        SwitchRow {
            label: "Cloudflare WARP"
            sub: ({ connected: "Connected", connecting: "Connecting", disconnecting: "Disconnecting" })[Sys.warp] ?? "Off"
            subColor: Sys.warp === "connected" ? Theme.success : Theme.fg1
            on: Sys.warp === "connected" || Sys.warp === "connecting"
            onToggled: Sys.toggleWarp()
        }
    }
    SGroup {
        SRow { label: "Edit connections"; sub: "Addresses, DNS and certificates, in the NetworkManager editor"; clickable: true; nav: true; onClicked: Net.settings() }
    }
}
