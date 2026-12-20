import QtQuick
import Quickshell
import qs
import qs.components
import qs.services

MenuCard {
    id: root
    required property string page
    property string armed: ""
    property string monitor: ""
    readonly property var info: Center.data
    readonly property var prefs: Center.prefs
    readonly property var game: Center.game
    readonly property var display: Center.displays.find(item => item.name === monitor) ?? Center.panel ?? Center.external
    readonly property var entries: rows(page)
    onPageChanged: armed = ""
    Timer { id: reset; interval: 4000; onTriggered: root.armed = "" }

    function confirm(key: string, action: var): void {
        if (armed === key) { armed = ""; action(); }
        else { armed = key; reset.restart(); }
    }
    function launch(command: var): void { Ui.close(); Quickshell.execDetached(command); }
    function rows(section: string): var {
        const result = [];
        function heading(title) { result.push({heading: title}); }
        function row(label, sub, run, picked, more) { result.push({label, sub, run, picked, more}); }
        function link(key, sub) { row(Center.names[key], sub || "", () => Center.open(key), undefined, true); }
        function choices(labels, current, run) { result.push({labels, current, run}); }
        function option(title, key, hint) { row(title, hint || "", () => prefs[key] = !prefs[key], prefs[key]); }
        function power() {
            heading(Center.profile + "  ·  " + Center.reason);
            choices(["Silent", "Balanced", "Performance"], ["power-saver", "balanced", "performance"].indexOf(Power.profile), index => {
                if (index === 2 && !info.strong) Center.flash("Performance needs full-power AC", true);
                else Power.setProfile(["power-saver", "balanced", "performance"][index]);
            });
        }
        function density() {
            heading("Tile density");
            choices(["Compact", "Expanded"], prefs.compact ? 0 : 1, index => prefs.compact = index === 0);
            option("Show output name", "labels", "On the volume slider");
        }
        function automatic() {
            row("Automatic game mode", "Steam · power, effects, HDR and idle protection", () => Center.act("manual", info.auto ? "on" : "off"), !!info.auto);
            option("Pause banners during games", "gameDnd", "Starts with the next Steam session");
        }
        function presets() {
            heading("EasyEffects · output preset");
            choices(["Music", "Movies", "Gaming", "Calls"], -1, index => Center.act("preset", ["Music", "Movie", "Game", "Calls"][index]));
            row("Open EasyEffects", "", () => launch(["easyeffects"]), undefined, true);
        }
        switch (section) {
        case "general": {
            heading(Center.mode ? Center.mode + " active · select it again to restore" : "Choose a mode");
            const modes = {Work: "Balanced on AC · neutral screen", Focus: "Quiet notifications · gentle warmth", Gaming: "Quiet notifications · neutral screen · Steam handles power", Cinema: "Quiet notifications · neutral screen · up to 55% brightness", Travel: "Power saver · up to 40% brightness", Night: "Warm screen · quiet notifications · up to 25% brightness"};
            for (const name of Object.keys(modes)) row(name, modes[name], () => Center.setMode(name), Center.mode === name);
            row(armed === "away" ? "Confirm Away" : "Away", "Locks and blanks the screen · Super+Shift+D to exit", () => confirm("away", () => launch([Theme.script("away-mode.sh"), "on"])));
            heading("Quick access");
            link("caffeine", Center.remaining ? Center.remaining + " min left" : "Timed idle protection");
            link("keyboard", info.layout);
            link("clipboard", info.private ? "History paused" : "Picker and privacy");
            link("capture", "Screenshot or screen recording");
            break;
        }
        case "appearance":
            density();
            heading("Eye comfort");
            choices(["Off", "Soft", "Warm", "Deep"], [0, 25, 50, 75].indexOf(Vars.eye.strength), index => Sys.setEye([0, 25, 50, 75][index]));
            break;
        case "bar":
            option("Live activities", "activities", "Games, backups, downloads, timers and controllers");
            option("Now playing", "media", "Show track titles while playing");
            row("Privacy indicators stay on", "Microphone, camera, screen sharing and recording");
            break;
        case "center":
            density();
            option("Context cards", "cards", "Games, external screens and metered connections");
            row("Arrange tiles", "Drag, hide or add · also available by holding a tile", () => Ui.open("qs", "edit"), undefined, true);
            break;
        case "dnd": {
            row("Do not disturb", Center.dnd + " · critical alerts still appear", () => Notifs.togglePaused(), Notifs.paused);
            choices(Center.playing ? ["30 min", "60 min", "This game"] : ["30 min", "60 min"], Notifs.deadline === -2 ? 2 : -1, index => Notifs.pauseUntil(index === 2 ? -2 : Date.now() + (index + 1) * 1800000));
            row("Group by application", "Click a stack to expand it", () => Notifs.toggleGroup(), Notifs.grouped);
            option("Pause during games", "gameDnd");
            heading("Banners by app · checked means allowed");
            const apps = Array.from(new Set(Array.from(Notifs.mutedApps).concat(Notifs.all.map(item => item.app))));
            if (!apps.length) row("No recent apps", "Apps appear here when a notification arrives");
            for (const app of apps) row(app || "Unknown app", "", () => Notifs.mute(app), !Notifs.mutedApps.includes(app));
            break;
        }
        case "display":
            for (const screen of Center.displays) row(screen.name, screen.enabled ? screen.mode + " · " + screen.hdr : "Disabled", () => monitor = screen.name, display?.name === screen.name);
            if (Center.external) {
                heading("Arrangement · follows display audio");
                choices(["Laptop", "Extend", "Mirror", "TV only"], -1, index => Center.act("display", ["laptop", "extend", "mirror", "external"][index]));
                if (Center.external.enabled) row("External HDR", Center.external.hdr, () => Center.act("mode", Center.external.name, Center.external.hdr === "hdr" ? "srgb" : "hdr"), Center.external.hdr === "hdr");
            }
            link("audio", Center.currentAudio);
            if (display?.enabled) {
                heading("Resolution and refresh rate · " + display.name);
                for (const mode of display.modes) {
                    const label = mode.replace("x", "×").replace("@", " · ").replace(/\.00Hz$/, " Hz");
                    row(label, "", () => Center.act("mode", display.name, mode), label === display.mode);
                }
            }
            break;
        case "audio":
            if (Center.headset) heading(Center.device(Center.headset));
            if (Center.output) {
                row("Prefer " + Center.currentAudio, "When reconnected without an external display", () => prefs.output = prefs.output === Center.output.name ? "" : Center.output.name, prefs.output === Center.output.name);
                row("Test output", Center.currentAudio, () => Quickshell.execDetached(["pw-play", "--target", Center.output.name, "/usr/share/sounds/alsa/Front_Center.wav"]));
            }
            if (prefs.output && prefs.output !== Center.output?.name) row("Forget preferred output", prefs.output, () => prefs.output = "");
            presets();
            break;
        case "effects": presets(); break;
        case "mic":
            row("Mute microphone", Audio.micApp || (Audio.source ? "Default input" : "No input"), () => Audio.toggleMic(), Audio.micMuted);
            for (const source of Audio.sources) row(source.label, "", () => Audio.setSource(source.name), source.active);
            break;
        case "battery": {
            const health = Power.health || info.health;
            const details = [info.watts, health ? "Health " + health + "%" : "", Center.temperature("BAT1", "Battery")];
            row(Power.label + " · " + Power.status, details.filter(Boolean).join("  ·  "));
            heading("Charge limit · " + Power.limit + "%");
            choices(["60%", "80%", "100%"], [60, 80, 100].indexOf(Power.limit), index => Center.act("limit", [60, 80, 100][index]));
            row("Charge to 100% once", "", () => Center.act("limit", "once"));
            power();
            row("Travel mode", "Power saver · dim display", () => Center.setMode("Travel"), Center.mode === "Travel");
            if (Center.panel?.enabled) {
                heading(Center.panel.mode);
                const modes = Center.panel.modes.filter(item => /^2880x1800@(60|120)\.00Hz$/.test(item)).reverse();
                if (modes.length) choices(modes.map(item => item.split("@")[1].replace(".00Hz", " Hz")), modes.findIndex(item => Center.panel.mode.endsWith(item.split("@")[1].replace(".00Hz", " Hz"))), index => Center.act("mode", Center.panel.name, modes[index]));
            }
            link("performance", Center.gpu);
            break;
        }
        case "game":
            row("Game overlay", Center.playing ? Center.gameLine : "Super+Shift+G · D-pad and A", () => Ui.open("overlay", ""), undefined, true);
            automatic();
            row("Reduce desktop effects", info.auto && Center.playing ? "Steam manages effects during this session" : "Manual game mode", info.auto && Center.playing ? undefined : () => Center.act("effects", info.effects ? "off" : "on"), !!info.effects);
            if (game) {
                heading(game.title + (game.running ? " · playing" : ""));
                choices(["Light", "Standard", "AAA"], ["light", "standard", "aaa"].indexOf(game.tier), index => Center.saveGame(game, "tier", ["light", "standard", "aaa"][index]));
                heading("FPS limit · applies at next launch");
                choices(["30", "60", "90", "120", "Off"], ["30", "60", "90", "120", "0"].indexOf(game.fps), index => Center.saveGame(game, "fps", ["30", "60", "90", "120", "0"][index]));
                row("MangoHud", "Steam launch options: kw gaming run %command%", () => Center.saveGame(game, "hud", !game.hud), game.hud);
                heading("Choose a game");
                for (const item of Center.games) row(item.title, item.tier + (item.running ? " · playing" : ""), () => Center.selected = item.id, item.id === game.id);
            }
            break;
        case "controller":
            row(Center.padLine, "Hold Back for the menu · in a game, opens the overlay");
            row("Desktop pointer", "Stick and button translation outside games", () => Center.pointer(), !!info.pointer);
            row("Bluetooth devices", "", () => Ui.open("qs", "bt"), undefined, true);
            row("Controller shortcuts", "", () => Ui.open("pad", ""), undefined, true);
            break;
        case "phone":
            row(Sys.phone.connected ? Sys.phoneLine : "Phone disconnected", Sys.phone.syncing ? "Syncing" : Sys.phone.synced ? "Syncthing connected" : "Sync unavailable");
            row("Open phone files", "", () => launch([Center.home + "/.local/bin/phone", "open"]));
            row("Mirror with scrcpy", "Requires an authorized ADB connection", () => launch(["scrcpy"]));
            row("Ring phone", "KDE Connect", () => Quickshell.execDetached([Center.home + "/.local/bin/phone", "ring"]));
            break;
        case "automation":
            automatic();
            link("audio", "Preferred output on reconnect");
            link("downloads", "Network guard · " + Center.downloads);
            link("general", "Modes restore only settings they still control");
            break;
        case "caffeine":
            if (Center.remaining) row("Stop staying awake", Center.remaining + " min remaining", () => Center.act("caffeine", 0));
            else {
                heading("Prevent idle sleep and automatic lock");
                choices(["15 min", "30 min", "1 hour", "2 hours"], -1, index => Center.act("caffeine", [15, 30, 60, 120][index]));
            }
            break;
        case "performance":
            row(Center.thermal || "Reading sensors…", Center.gpu + (info.renderer ? " · Game devices: " + info.renderer : ""));
            power();
            link("battery", info.watts);
            break;
        case "capture":
            choices(["Region", "Window", "Screen"], -1, index => Center.capture(["region", "window", "output"][index]));
            row(info.recording ? "Stop recording" : "Record screen…", "Choose a source · WebM without audio", () => { Center.act("record", info.recording ? "stop" : "start"); Ui.close(); }, !!info.recording);
            row("Open screenshots", "", () => launch(["xdg-open", Center.home + "/stuff/screenshots"]));
            break;
        case "downloads":
            row(Center.downloads, info.media?.length ? "Running: " + info.media.join(", ") : "Media services idle");
            if (info.hotspot || Net.d.metered.on) row("Data saver", Center.usage + " · measured since first check");
            row("Steam downloads", "", () => launch(["steam", "steam://open/downloads"]));
            row("View guard status", "Read only", () => launch(["kitty", "--hold", Center.home + "/.local/bin/kw", "media"]));
            break;
        case "keyboard":
            row(info.layout || "Keyboard layout", "Switch layout", () => { Quickshell.execDetached(["hyprctl", "switchxkblayout", "all", "next"]); Center.refresh(); });
            heading("Keyboard lighting");
            choices(["Off", "Low", "Medium", "High"], Number(info.backlight), index => Center.act("led", ["off", "low", "med", "high"][index]));
            row("Keyboard shortcuts", "Super+/", () => Ui.open("keys", ""));
            break;
        case "backup":
            row(info.backup ? "Backup running" : "Last successful backup", info.last || "No success marker");
            if (!info.backup) row(armed === "backup" ? "Confirm cloud backup" : "Back up now", info.safeBackup ? "Uploads to R2 · uses existing retention policy" : "Requires a confirmed unmetered connection", info.safeBackup ? () => confirm("backup", () => Center.act("backup")) : undefined);
            break;
        case "clipboard":
            row("Open clipboard picker", "Super+V · pinned items and history", () => launch([Center.home + "/.config/hypr/scripts/clipboard-picker.sh"]));
            row("Pause clipboard history", "Skip new items for this login · existing history stays", () => Center.act("private", info.private ? "off" : "on"), !!info.private);
            break;
        case "maintenance":
            link("backup", info.last || "Backup status");
            link("downloads", Center.downloads);
            link("performance", Center.thermal);
            for (const command of ["doctor", "services", "packages"]) row(({doctor: "System check", services: "Service status", packages: "Check package drift"})[command], "kw " + command, () => launch(["kitty", "--hold", Center.home + "/.local/bin/kw", command]));
            break;
        case "about":
            row("KW Desktop", "Hyprland · Quickshell on Arch Linux");
            row("Control Center", "Super+A · hold a tile to customize");
            row("KW Settings", "Super+I · kw settings");
            row("Game overlay", "Super+Shift+G · kw overlay");
            row("All shortcuts", "Super+/", () => Ui.open("keys", ""));
        }
        return result;
    }

    Repeater {
        model: root.entries.length
        delegate: Column {
            id: entry
            required property int index
            readonly property var item: root.entries[index] ?? ({})
            width: parent.width
            Caption { visible: !!entry.item.heading; text: entry.item.heading || "" }
            MenuRow {
                visible: !!entry.item.label
                label: entry.item.label || ""
                sub: entry.item.sub || ""
                enabled: !!entry.item.run
                navigable: enabled
                picked: !!entry.item.picked
                checkable: entry.item.picked !== undefined
                submenu: !!entry.item.more
                onClicked: if (entry.item.run) entry.item.run()
            }
            Row {
                width: parent.width
                spacing: 4
                visible: !!entry.item.labels
                Repeater {
                    model: entry.item.labels?.length ?? 0
                    delegate: Btn {
                        id: choice
                        required property int index
                        readonly property bool selected: entry.item.current === index
                        width: (entry.width + 4) / (entry.item.labels?.length || 1) - 4
                        height: 36
                        base: selected ? Theme.alpha(Theme.success, 0.13) : Theme.bg2
                        onClicked: entry.item.run(index)
                        T {
                            anchors.centerIn: parent
                            text: entry.item.labels?.[choice.index] || ""
                            font.pixelSize: 12
                            color: choice.selected ? Theme.success : Theme.fg0
                        }
                    }
                }
            }
        }
    }
}
