import QtQuick
import qs
import qs.components
import qs.services

// VPN: the authenticator code is asked here, in place. The password comes from
// the keyring; its field shows only when none is saved yet or the last sign-in
// failed (it may have changed).
MenuCard {
    id: root

    property bool page: false   // inside Settings, whose switch disconnects

    readonly property bool showing: Ui.view === "vpn"
    readonly property bool asking: !Net.vpnOn && Net.vpnState !== "disconnecting"
    readonly property bool busy: Net.vpnState === "connecting"

    spacing: 4
    onShowingChanged: if (showing && asking) {
        Net.vpnAsk();
        pass.text = "";
        code.grab();
    }

    // A code works once: after a refusal the field is empty and ready again.
    Connections {
        target: Net
        function onVpnErrorChanged() {
            if (Net.vpnError !== "" && root.showing) code.grab();
        }
    }

    function submit(): void {
        Net.vpnConnect(code.text.replace(/ /g, ""), pass.text);
    }

    // The code and password fold away once sent; a failure brings them back with the reason.
    Collapsible {
        open: root.asking && !root.busy
        gap: 0
        // Back after a refusal: the field takes the keyboard again, emptied.
        onOpenChanged: if (open && root.showing) code.grab()
        Column {
            width: parent.width
            spacing: 6
            topPadding: 2
            bottomPadding: 4

            Field {
                id: code
                x: 2
                width: parent.width - 4
                digits: true
                placeholder: "Authenticator code, then Enter"
                busy: root.busy
                onAccepted: root.submit()
                onCancelled: Ui.view = ""
            }
            Field {
                id: pass
                x: 2
                width: parent.width - 4
                visible: Net.vpnNeedsPassword
                password: true
                placeholder: Net.vpnError !== "" ? "Password, only if it changed" : "VPN password"
                busy: root.busy
                onAccepted: root.submit()
                onCancelled: Ui.view = ""
            }
            T {
                x: 6
                width: parent.width - 12
                visible: text !== ""
                text: Net.vpnError
                font.pixelSize: 11
                color: Theme.error
                wrapMode: Text.Wrap
                elide: Text.ElideNone
            }
        }
    }
    Collapsible {
        open: root.busy
        gap: 0
        Item {
            width: parent.width
            height: 36
            Spinner {
                x: 11
                anchors.verticalCenter: parent.verticalCenter
            }
            T {
                x: 38
                anchors.verticalCenter: parent.verticalCenter
                text: "Connecting…"
                color: Theme.accent
            }
        }
    }
    MenuRow {
        visible: !root.asking && !root.page
        icon: "x"
        label: "Disconnect"
        onClicked: Net.vpnStop()
    }
    Sep { visible: root.asking || !root.page }
    MenuRow {
        icon: "gear-six"
        label: root.page ? "Edit connections" : "VPN settings"
        onClicked: Net.vpnSettings()
    }
}
