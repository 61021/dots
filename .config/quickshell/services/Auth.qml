pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Services.Polkit

// Password prompts: the shell is the session's polkit agent. `flow` is the
// request waiting for an answer, or null. The password goes from the field
// straight to polkit's own helper; nothing here keeps it.
Singleton {
    readonly property var flow: agent.isActive ? agent.flow : null

    PolkitAgent {
        id: agent
    }
}
