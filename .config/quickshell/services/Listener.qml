import QtQuick
import Quickshell
import Quickshell.Io

// A long-lived script whose stdout is the data: one line per update. It comes
// back two seconds after it dies, so a crashed listener never leaves the bar stale.
Scope {
    id: root

    property list<string> command
    signal line(string text)

    function sig(n: int): void {
        if (proc.running) proc.signal(n);
    }

    Process {
        id: proc
        command: root.command
        running: true
        stdout: SplitParser {
            onRead: data => root.line(data)
        }
        onExited: restart.start()
    }
    Timer {
        id: restart
        interval: 2000
        onTriggered: proc.running = true
    }
}
