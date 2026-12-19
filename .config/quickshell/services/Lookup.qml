pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

// Everything the launcher finds besides apps: a sum typed into it, emoji after
// a ":", and files and folders in the home folder, searched live with fd so a
// file made a second ago shows up too.
Singleton {
    id: root

    property string query: ""
    property var files: []
    readonly property bool busy: wait.running || fd.running
    readonly property string home: Quickshell.env("HOME")
    readonly property var emoji: emojiFile.text().split("\n").filter(l => l !== "").map(l => l.split("\t"))
    readonly property var items: build(query, Apps.results, files)

    FileView {
        id: emojiFile
        path: Quickshell.shellDir + "/launcher/emoji.tsv"
        blockLoading: true
        printErrors: false
    }

    // A sum: digits, operators and brackets only, so nothing typed can run as code.
    function calc(text: string): string {
        const s = text.replace(/,/g, "").replace(/[x×]/g, "*").replace(/÷/g, "/").replace(/\^/g, "**").replace(/(\d+(?:\.\d+)?)%/g, "($1/100)");
        if (!/\d/.test(s) || !/[-+*/]/.test(s.replace(/^\s*-/, "")) || /[^\d\s.+\-*/()]/.test(s)) return "";
        try {
            const v = Function("return (" + s + ")")();
            return typeof v === "number" && isFinite(v) ? String(Number(v.toPrecision(12))) : "";
        } catch (e) {
            return "";
        }
    }

    function build(text: string, apps: var, found: var): var {
        const q = text.trim();
        if (q.startsWith(":")) {
            const terms = q.slice(1).toLowerCase().split(/\s+/).filter(t => t !== "");
            if (terms.length === 0) return [];
            return emoji.filter(r => terms.every(t => r[1].includes(t)))
                .sort((a, b) => Apps.fit(terms[0], b[1]) - Apps.fit(terms[0], a[1]) || a[1].length - b[1].length)
                .slice(0, 60)
                .map(r => ({ kind: "emoji", title: r[1][0].toUpperCase() + r[1].slice(1), glyph: r[0], value: r[0] }));
        }
        const out = [];
        const sum = calc(q);
        if (sum !== "") out.push({ kind: "calc", title: sum, sub: "Enter copies it", value: sum });
        // Apps that fit well, then files, then apps that only share the letters.
        const lq = q.toLowerCase();
        const strong = e => lq === "" || Apps.fit(lq, e.name.toLowerCase()) >= 60;
        const row = e => ({ kind: "app", title: e.name, entry: e });
        return out.concat(apps.filter(strong).map(row), found, apps.filter(e => !strong(e)).map(row));
    }

    function icon(path: string, dir: bool): string {
        const ext = path.slice(path.lastIndexOf(".") + 1).toLowerCase();
        const kinds = [
            [["png", "jpg", "jpeg", "webp", "gif", "svg", "heic", "avif"], "image-x-generic"],
            [["mp4", "mkv", "webm", "mov", "avi"], "video-x-generic"],
            [["mp3", "flac", "ogg", "oga", "wav", "m4a", "opus"], "audio-x-generic"],
            [["pdf"], "application-pdf"],
            [["zip", "tar", "gz", "xz", "zst", "7z", "rar"], "package-x-generic"],
            [["doc", "docx", "odt"], "x-office-document"],
            [["xls", "xlsx", "ods", "csv"], "x-office-spreadsheet"],
            [["ppt", "pptx", "odp"], "x-office-presentation"]
        ];
        let name = dir ? "folder" : "text-x-generic";
        for (const k of kinds)
            if (!dir && k[0].includes(ext)) name = k[1];
        return Quickshell.iconPath(name, true);
    }

    // Files wait for a short pause in typing and three letters, and never cover a sum or emoji.
    onQueryChanged: {
        files = [];
        fd.running = false;
        const q = query.trim();
        if (q.length >= 3 && !q.startsWith(":") && calc(q) === "") wait.restart();
        else wait.stop();
    }
    Timer {
        id: wait
        interval: 120
        onTriggered: {
            const q = root.query.trim();
            const pattern = q.split(/\s+/).map(t => t.replace(/[.*+?^${}()|[\]\\]/g, "\\$&")).join(".*");
            fd.asked = q;
            fd.command = ["fd", "--ignore-case", "--max-results", "60", "--exclude", "Games", "--exclude", "paru",
                "--exclude", "wordlists", "--exclude", "rescue", "--exclude", "node_modules", "--exclude", "stuff/archives/chatgpt", pattern, root.home];
            fd.running = true;
        }
    }
    Process {
        id: fd
        property string asked: ""
        stdout: StdioCollector {
            onStreamFinished: {
                if (fd.asked !== root.query.trim()) return;
                const term = fd.asked.toLowerCase().split(/\s+/)[0];
                const rows = text.split("\n").filter(l => l !== "").map(l => {
                    const dir = l.endsWith("/");
                    const path = dir ? l.slice(0, -1) : l;
                    const cut = path.lastIndexOf("/");
                    const name = path.slice(cut + 1);
                    return { kind: "file", title: name, sub: path.slice(0, cut).replace(root.home, "~"), value: path,
                        path: root.icon(path, dir),
                        // Code trees hold many names like "invoices"; his documents come first.
                        score: Apps.fit(term, name.toLowerCase()) - (path.includes("/stuff/code/") ? 25 : 0) };
                });
                rows.sort((a, b) => b.score - a.score || a.value.length - b.value.length);
                root.files = rows.slice(0, 12);
            }
        }
    }

    function open(item: var): void {
        if (item.kind === "app") Apps.launch(item.entry);
        else if (item.kind === "file") Apps.run(["xdg-open", item.value], "");
        else Apps.run(["wl-copy", "--", item.value], "");
    }
}
