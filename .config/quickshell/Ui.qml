pragma Singleton

import QtQuick
import Quickshell
import qs.services

// What is open: one popup at a time ("qs" Quick settings, "dm" date menu,
// "run" the launcher, "keys" the keys sheet) on the monitor that had focus when it opened, and
// inside Quick settings one menu (wifi | bt | profile | eye | power | audio).
Singleton {
    id: root

    property string popup: ""
    property string view: ""
    property var screen: null
    // True while arrows or Tab are moving through a menu: focus rings show.
    property bool keyNav: false
    // A tooltip showed a moment ago: the next one opens at once, without the wait.
    property bool tipWarm: false
    property Timer tipCool: Timer {
        interval: 400
        onTriggered: root.tipWarm = false
    }
    // Where the tray caret sits on the bar (popup "tray" opens under it; bar/Tray.qml sets it).
    property real trayX: 0
    // Width of the raised middle of the bar; the date menu grows out of it (bar/Bar.qml sets it).
    property real crestW: 180

    function open(name: string, v: string): void {
        if (popup === "") screen = Hypr.focusedScreen();
        view = name === "qs" ? v : "";
        popup = name;
    }
    function close(): void {
        keyNav = false;
        popup = "";
        view = "";
    }
    function toggle(name: string): void {
        if (popup === name) close();
        else open(name, "");
    }
    // Super+N / Super+B: Quick settings straight on a menu; closes when it already shows.
    function toggleView(v: string): void {
        if (popup === "qs" && view === v) close();
        else open("qs", v);
    }
    // A menu's arrow: open it, or fold it when it is the one showing.
    function setView(v: string): void {
        view = view === v ? "" : v;
    }
    // Escape: fold the open menu first, then close.
    function back(): void {
        if (view !== "") view = "";
        else close();
    }
}
