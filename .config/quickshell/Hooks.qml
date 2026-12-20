import QtQuick
import Quickshell
import qs
import qs.services

// What opening and folding things sets off outside the shell: scans that run
// only while their menu shows, and fresh state for toggles only a script can read.
Scope {
    id: root

    property string lastView: ""
    property string lastPopup: ""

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
            // kw-pad-desktop reads this: while the launcher shows, A is Enter rather than a click at the pointer.
            if (now === "run") Quickshell.execDetached(["touch", Quickshell.env("XDG_RUNTIME_DIR") + "/kw-launcher"]);
            else if (was === "run") Quickshell.execDetached(["rm", "-f", Quickshell.env("XDG_RUNTIME_DIR") + "/kw-launcher"]);
            if (now === "qs") {
                Sys.refresh("eye");
                Sys.refresh("tv");
                Sys.readBrightness();
            }
        }
    }
}
