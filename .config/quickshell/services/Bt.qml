pragma Singleton

import QtQuick
import Quickshell
import qs

// Bluetooth through scripts/bt-listen.py (BlueZ over D-Bus, its own pairing
// agent): `d` is the hot state with the connected devices the bar shows,
// `list` the menu rows. Commands go back over the listener's FIFO.
Singleton {
    id: root

    property var d: ({ on: false, scanning: false, busy: "", act: "", err: "", count: 0, summary: "", devs: [] })
    property var list: ({ mine: [], nearby: [] })
    property string forget: ""   // device path armed for forgetting

    Listener {
        command: [Theme.script("bt-listen.py")]
        onLine: text => {
            try {
                if (text.startsWith("LIST ")) root.list = JSON.parse(text.slice(5));
                else root.d = JSON.parse(text);
            } catch (e) {}
        }
    }

    function send(words: list<string>): void {
        Quickshell.execDetached([Theme.script("bt-send")].concat(words));
    }
    // The menu is showing: scan and list nearby devices only while it is.
    function scanning(on: bool): void {
        send([on ? "open" : "close"]);
        if (!on) forget = "";
    }
    function rescan(): void { send(["rescan"]); }
    function power(on: bool): void { send(["power", on ? "on" : "off"]); }
    function rowClick(dev: var, mine: bool): void {
        if (forget === dev.path) return;
        send([!mine ? "pair" : dev.conn ? "disconnect" : "connect", dev.path]);
    }
    function rowForget(dev: var): void {
        if (forget === dev.path) {
            forget = "";
            send(["forget", dev.path]);
        } else {
            forget = dev.path;
            disarm.restart();
        }
    }
    Timer {
        id: disarm
        interval: 3000
        onTriggered: root.forget = ""
    }
    function settings(): void {
        Ui.close();
        Quickshell.execDetached(["blueman-manager"]);
    }
}
