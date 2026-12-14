pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import qs

// dunst owns notifications; this reads its history for the date menu (grouped,
// newest first) and its paused state. Polled only while the date menu shows,
// which is also how toasts held back by the kw-dm-quiet rule reach its list.
Singleton {
    id: root

    property var hist: []     // [{key, ids, app, summary, body, count, age}]
    property bool paused: false
    property string waiting: ""   // "3 waiting" while paused with toasts held

    function key(n: var): string {
        return n.app + "\u001f" + n.summary;
    }

    Process {
        id: histJob
        command: [Theme.script("kw-notif-history.sh"), "12"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const rows = JSON.parse(text);
                    for (const n of rows) n.key = root.key(n);
                    root.hist = rows;
                } catch (e) {}
            }
        }
    }
    Process {
        id: dndJob
        command: [Theme.script("kw-state.sh"), "dnd"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const o = JSON.parse(text);
                    root.paused = o.state !== "connected";
                    root.waiting = o.detail;
                } catch (e) {}
            }
        }
    }
    function refresh(): void {
        if (!histJob.running) histJob.running = true;
        if (!dndJob.running) dndJob.running = true;
    }
    Timer {
        interval: 2000
        repeat: true
        running: Ui.popup === "dm"
        triggeredOnStart: true
        onTriggered: root.refresh()
    }
    Timer {
        id: soon
        interval: 200
        onTriggered: root.refresh()
    }

    // The row leaves at once; dunst catches up behind it.
    function dismiss(n: var): void {
        hist = hist.filter(x => x.key !== n.key);
        Quickshell.execDetached(["sh", "-c", "for id in $1; do dunstctl history-rm \"$id\"; done", "sh", n.ids]);
        soon.restart();
    }
    function clear(): void {
        hist = [];
        Quickshell.execDetached(["dunstctl", "history-clear"]);
        soon.restart();
    }
    function togglePaused(): void {
        paused = !paused;
        Quickshell.execDetached(["dunstctl", "set-paused", paused ? "true" : "false"]);
        soon.restart();
    }
}
