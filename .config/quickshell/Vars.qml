pragma Singleton

import QtQuick
import Quickshell

// State that scripts push in with `scripts/kw set <name> <value>`, because the
// shell has no signal for it (F7/F8 brightness, hyprsunset, a running eject).
Singleton {
    property int brightness: 50
    // False when brightness.sh finds no screen it can set.
    property bool canDim: true
    property var eye: ({ state: "disconnected", detail: "", strength: 0 })
    property var tv: ({ state: "disconnected", detail: "" })
    property var driveAct: ({ disk: "", text: "" })

    function set(name: string, value: string): void {
        switch (name) {
        case "brightness": brightness = parseInt(value) || brightness; break;
        case "eye": case "tv": case "driveAct":
            try { this[name] = JSON.parse(value); } catch (e) { console.warn("kw set", name, "bad JSON:", value); }
            break;
        default: console.warn("kw set: unknown name", name);
        }
    }
}
