pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import qs

// Workspaces, straight from Hyprland's event feed: one entry per occupied
// workspace plus each monitor's visible one, with an icon per window.
Singleton {
    id: root

    // "" until the window's app is known (a moment after the shell starts):
    // an empty slot beats a wrong icon.
    function icon(top: var): string {
        const app = (top.wayland ? top.wayland.appId : "") || top.lastIpcObject.class || "";
        if (app === "") return "";
        const entry = DesktopEntries.heuristicLookup(app);
        const found = Quickshell.iconPath(entry && entry.icon !== "" ? entry.icon : app, true);
        return found !== "" ? found : Quickshell.iconPath("application-x-executable");
    }

    // [{id, monitor, active, urgent, icons}], by id
    readonly property var ws: {
        const out = [];
        for (const w of Hyprland.workspaces.values) {
            if (w.id <= 0) continue;   // special workspaces
            const tops = w.toplevels.values;
            if (tops.length === 0 && !w.active) continue;
            out.push({
                id: w.id,
                monitor: w.monitor ? w.monitor.name : "",
                active: w.active,
                urgent: w.urgent && !w.active,
                icons: tops.map(t => root.icon(t)).sort()
            });
        }
        return out.sort((a, b) => a.id - b.id);
    }
    readonly property var byId: {
        const map = {};
        for (const w of ws) map[w.id] = w;
        return map;
    }

    // Which workspaces belong to which monitor (the docked layout binds 1-5 and
    // 6-10 to a screen each). Read again whenever the set of monitors changes.
    property var bound: ({})
    Process {
        id: rules
        command: ["hyprctl", "-j", "workspacerules"]
        stdout: StdioCollector {
            onStreamFinished: {
                const map = {};
                try {
                    for (const r of JSON.parse(text)) {
                        const id = parseInt(r.workspaceString);
                        if (!r.monitor || isNaN(id) || String(id) !== r.workspaceString) continue;
                        (map[r.monitor] = map[r.monitor] ?? []).push(id);
                    }
                } catch (e) {}
                root.bound = map;
            }
        }
    }
    Connections {
        target: Hyprland.monitors
        function onValuesChanged() { rules.running = true; }
    }
    Component.onCompleted: {
        rules.running = true;
        Hyprland.refreshToplevels();
    }

    // The workspace the bar's spare pill opens, per monitor: the first free one
    // after its last pill (else the lowest free one) among those bound to it;
    // 0 while the monitor already shows an empty workspace.
    readonly property var next: {
        const out = {}, listed = ws.map(w => w.id);
        for (const m of Hyprland.monitors.values) {
            const mine = ws.filter(w => w.monitor === m.name);
            if (mine.length === 0) continue;
            const all = bound[m.name] ?? [1, 2, 3, 4, 5, 6, 7, 8, 9, 10];
            const free = all.filter(i => !listed.includes(i)).sort((a, b) => a - b);
            const after = free.filter(i => i > mine[mine.length - 1].id);
            const onEmpty = mine.some(w => w.active && w.icons.length === 0);
            out[m.name] = onEmpty || free.length === 0 ? 0 : (after.length > 0 ? after[0] : free[0]);
        }
        return out;
    }

    function activeOn(monitor: string): int {
        for (const m of Hyprland.monitors.values)
            if (m.name === monitor && m.activeWorkspace) return m.activeWorkspace.id;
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
