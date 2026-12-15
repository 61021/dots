pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland

// The launcher's list: every app with a menu entry, how often each was opened,
// and the search. Apps start through Hyprland, the way a key bind starts them:
// they get the session's environment and outlive the shell.
Singleton {
    id: root

    readonly property var all: DesktopEntries.applications.values.filter(e => !e.noDisplay)
    property var counts: ({})
    property string query: ""
    readonly property var results: search(query)

    FileView {
        id: store
        path: Quickshell.statePath("launches.json")
        blockLoading: true
        printErrors: false
    }
    // The counts rofi kept, read once so the first list is already in his order.
    FileView {
        id: rofi
        path: Quickshell.env("HOME") + "/.cache/rofi3.druncache"
        blockLoading: true
        printErrors: false
    }
    Component.onCompleted: {
        const saved = store.text();
        if (saved !== "") {
            try {
                counts = JSON.parse(saved);
            } catch (e) {}
            return;
        }
        const seed = {};
        for (const line of rofi.text().split("\n")) {
            const m = line.match(/^(\d+) (.+)\.desktop$/);
            if (m && m[1] !== "0") seed[m[2]] = parseInt(m[1]);
        }
        counts = seed;
    }

    function icon(e: var): string {
        if (e.icon.startsWith("/")) return e.icon;
        const found = Quickshell.iconPath(e.icon, true);
        return found !== "" ? found : Quickshell.iconPath("application-x-executable");
    }

    // How well `q` fits `s`: the whole name, its start, the start of a word,
    // anywhere inside, then its letters in order (fewer gaps, more word starts).
    function fit(q: string, s: string): int {
        if (s === q) return 100;
        if (s.startsWith(q)) return 90;
        const at = s.indexOf(q);
        if (at > 0) return /[^a-z0-9]/.test(s[at - 1]) ? 80 : 60;
        let i = 0, gaps = 0, last = -1, starts = 0;
        for (let k = 0; k < s.length && i < q.length; k++) {
            if (s[k] !== q[i]) continue;
            if (last >= 0 && k > last + 1) gaps++;
            if (k === 0 || /[^a-z0-9]/.test(s[k - 1])) starts++;
            last = k;
            i++;
        }
        return i < q.length ? 0 : Math.max(10, Math.min(58, 50 - gaps * 8 + starts * 6));
    }
    // Every word typed must fit the name, or be found in the entry's other
    // words. Best fit first; among equals the app opened more often.
    function search(text: string): var {
        const terms = text.toLowerCase().split(/\s+/).filter(t => t !== "");
        const out = [];
        for (const e of all) {
            const name = e.name.toLowerCase();
            let score = 0;
            for (const t of terms) {
                let s = fit(t, name);
                if (s === 0 && (e.genericName + " " + e.keywords.join(" ") + " " + e.id).toLowerCase().includes(t)) s = 30;
                if (s === 0) {
                    score = -1;
                    break;
                }
                score += s;
            }
            if (score >= 0) out.push({ entry: e, score: score, count: counts[e.id] ?? 0 });
        }
        out.sort((a, b) => b.score - a.score || b.count - a.count || a.entry.name.localeCompare(b.entry.name));
        return out.map(o => o.entry);
    }

    function quote(s: string): string {
        return "'" + s.replace(/'/g, "'\\''") + "'";
    }
    function run(command: var, dir: string): void {
        const line = (dir !== "" ? "cd " + quote(dir) + " && " : "") + command.map(a => quote(String(a))).join(" ");
        Hyprland.dispatch("hl.dsp.exec_cmd([==[" + line + "]==])");
    }
    function launch(e: var): void {
        const next = Object.assign({}, counts);
        next[e.id] = (next[e.id] ?? 0) + 1;
        counts = next;
        store.setText(JSON.stringify(next));
        const command = Array.from(e.command);
        run(e.runInTerminal ? ["kitty", "-e"].concat(command) : command, e.workingDirectory);
    }
}
