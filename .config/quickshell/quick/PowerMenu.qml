import QtQuick
import Quickshell
import qs
import qs.components

// Lock, suspend, Away mode, and Restart / Power off behind a second click:
// the first one arms the row for three seconds.
MenuCard {
    id: root

    property string armed: ""
    readonly property string sound: Quickshell.env("HOME") + "/.local/bin/kw-sound"

    Timer {
        id: disarm
        interval: 3000
        onTriggered: root.armed = ""
    }
    Connections {
        target: Ui
        function onViewChanged() { root.armed = ""; }
    }
    function arm(action: string): void {
        if (armed === action) {
            armed = "";
            Ui.close();
            // The logout sound comes from kw-shutdown-sound, which hears every shutdown.
            Quickshell.execDetached(["systemctl", action]);
            return;
        }
        armed = action;
        disarm.restart();
        Quickshell.execDetached([sound, "-v", ".7", "-g", "80", "dialog-warning-auth"]);
    }

    MenuRow {
        icon: "lock-key"
        label: "Lock"
        onClicked: {
            Ui.close();
            Quickshell.execDetached([Quickshell.env("HOME") + "/.local/bin/kw-lock"]);
        }
    }
    MenuRow {
        icon: "moon-stars"
        label: "Suspend"
        onClicked: {
            Ui.close();
            Quickshell.execDetached(["sh", "-c", "systemctl suspend-then-hibernate || systemctl suspend"]);
        }
    }
    // Away mode lives here, not in the grid: it is a way of leaving, and while
    // it runs the screen is locked and dark anyway (Super+Shift+D exits).
    MenuRow {
        icon: "door-open"
        label: "Away mode"
        sub: "Lock and keep running with the lid shut"
        onClicked: {
            Ui.close();
            Quickshell.execDetached([Theme.script("away-mode.sh"), "toggle"]);
        }
    }
    MenuRow {
        icon: "arrows-clockwise"
        label: root.armed === "reboot" ? "Click again to restart" : "Restart"
        danger: true
        armed: root.armed === "reboot"
        onClicked: root.arm("reboot")
    }
    MenuRow {
        icon: "power"
        label: root.armed === "poweroff" ? "Click again to power off" : "Power off"
        danger: true
        armed: root.armed === "poweroff"
        onClicked: root.arm("poweroff")
    }
}
