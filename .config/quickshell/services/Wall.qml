pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

// The wallpaper on each monitor, for the bar's glass: {monitor: path}.
// `kw refresh wall` after a change reads it again.
Singleton {
    id: root

    property var paths: ({})
    function refresh(): void { query.running = true; }

    Process {
        id: query
        running: true
        command: ["awww", "query"]
        stdout: StdioCollector {
            onStreamFinished: {
                const map = {};
                for (const line of text.split("\n")) {
                    const m = line.match(/^\S*: (\S+): .*image: (.+)$/);
                    if (m) map[m[1]] = m[2];
                }
                root.paths = map;
            }
        }
    }
    // The daemon can still be starting when the shell does.
    Timer {
        interval: 3000
        repeat: true
        running: Object.keys(root.paths).length === 0
        onTriggered: root.refresh()
    }
}
