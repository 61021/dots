pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Hyprland
import qs

// Workspaces: scripts/workspaces.py lists the pills (occupied workspaces plus
// each monitor's visible one, with their window icons); Hyprland's own event
// feed says which one is active, so the highlight moves the moment it changes.
Singleton {
    id: root

    property var ws: []          // [{id, monitor, active, urgent, icons}]
    property var byId: ({})
    property var next: ({})      // monitor -> next free workspace, 0 = none to offer

    Listener {
        command: [Theme.script("workspaces.py")]
        onLine: text => {
            let o;
            try { o = JSON.parse(text); } catch (e) { return; }
            const map = {};
            for (const w of o.ws) map[w.id] = w;
            root.byId = map;
            root.next = o.next;
            root.ws = o.ws;
        }
    }

    function activeOn(monitor: string): int {
        for (const m of Hyprland.monitors.values)
            if (m.name === monitor && m.activeWorkspace) return m.activeWorkspace.id;
        for (const w of ws)
            if (w.monitor === monitor && w.active) return w.id;
        return -1;
    }
    function focus(id: int): void {
        Hyprland.dispatch(`hl.dsp.focus({ workspace = ${id} })`);
    }
    function step(dir: int): void {
        Hyprland.dispatch(`hl.dsp.focus({ workspace = [[m${dir > 0 ? "+1" : "-1"}]] })`);
    }
    function focusedScreen(): var {
        const name = Hyprland.focusedMonitor ? Hyprland.focusedMonitor.name : "";
        for (const s of Quickshell.screens) if (s.name === name) return s;
        return Quickshell.screens[0] ?? null;
    }
}
