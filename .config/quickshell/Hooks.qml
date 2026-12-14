import QtQuick
import Quickshell
import qs
import qs.services

// What opening and folding things sets off outside the shell: scans that run
// only while their menu shows, fresh state for toggles only a script can read,
// and dunst rules that keep toasts from covering an open menu.
Scope {
    id: root

    property string lastView: ""
    property string lastPopup: ""

    function dunst(rule: string, on: bool): void {
        Quickshell.execDetached(["dunstctl", "rule", rule, on ? "enable" : "disable"]);
    }

    Connections {
        target: Ui
        function onViewChanged() {
            const was = root.lastView, now = Ui.view;
            root.lastView = now;
            if (was === "wifi") Net.scanning(false);
            if (was === "bt") Bt.scanning(false);
            if (now === "wifi") Net.scanning(true);
            if (now === "bt") Bt.scanning(true);
        }
        function onPopupChanged() {
            const was = root.lastPopup, now = Ui.popup;
            root.lastPopup = now;
            // Bluetooth toasts are muted while Quick settings shows the change itself;
            // with the date menu open, toasts land in its list instead of over it.
            if (was === "qs") root.dunst("kw-qs-quiet", false);
            if (was === "dm") root.dunst("kw-dm-quiet", false);
            if (now === "qs") {
                root.dunst("kw-qs-quiet", true);
                Sys.refresh("eye");
                Sys.refresh("tv");
                Sys.readBrightness();
            }
            if (now === "dm") root.dunst("kw-dm-quiet", true);
        }
    }

    // A menu that died with an old shell must never leave toasts muted.
    Component.onCompleted: {
        dunst("kw-qs-quiet", false);
        dunst("kw-dm-quiet", false);
    }
}
