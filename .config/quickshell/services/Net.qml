pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import qs

// NetworkManager through scripts/nm-listen.py: `d` is the hot state (icon,
// connection, radio, VPN, metered), `list` the Wi-Fi rows, sent only when the
// set of networks changes. What the menu itself is doing lives here too
// (connecting, a password prompt, a row armed for forgetting).
Singleton {
    id: root

    property var d: ({
        icon: Theme.icon("wifi-x"), label: "--", tip: "", state: "offline", radio: true,
        conn: { ssid: "", uuid: "", signal: 0, icon: "wifi-none", sec: false, band: "", ip: "", sub: "" },
        busy: "", scanning: false,
        vpn: { state: "disconnected", name: "" },
        metered: { on: false, conn: "" }
    })
    property var list: ({ known: [], others: [] })

    property string busy: ""         // SSID this menu is connecting to
    property string error: ""
    property string prompt: ""       // SSID waiting for a password
    property string forget: ""       // SSID armed for forgetting
    property string radioWant: ""    // "on" | "off" while nmcli works
    property string meteredWant: ""  // "yes" | "no" while metered.sh works

    readonly property bool radio: radioWant !== "" ? radioWant === "on" : d.radio
    readonly property bool connecting: d.busy !== "" || busy !== ""
    // SSID being joined, for the bar: from the click on, and never over a wired link.
    readonly property string joining: d.state === "wired" ? "" : busy !== "" ? busy : d.busy
    // VPN (dev2-uat through scripts/vpn-toggle.sh): its code is asked in the VPN menu.
    property string vpnError: ""
    property bool vpnNeedsPassword: false   // nothing saved yet, or the last sign-in failed
    property bool vpnStopping: false
    readonly property bool vpnOn: d.vpn.state === "connected" && !vpnStopping
    readonly property string vpnState: vpnStopping ? "disconnecting" : vpnJob.running ? "connecting" : d.vpn.state

    function rowBusy(ssid: string): bool {
        return busy === ssid || d.busy === ssid;
    }

    Listener {
        id: listener
        command: [Theme.script("nm-listen.py")]
        onLine: text => {
            try {
                if (text.startsWith("LIST ")) root.list = JSON.parse(text.slice(5));
                else root.d = JSON.parse(text);
            } catch (e) {}
        }
    }

    // The Wi-Fi menu is showing: scan now and every 15 s; stop when it folds.
    function scanning(on: bool): void {
        listener.sig(on ? 10 : 12);  // SIGUSR1 / SIGUSR2
        // A failure that landed while the menu was closed is old news once something else connected.
        if (on && (d.conn.ssid !== "" || d.state === "wired")) error = "";
        if (!on) {
            prompt = "";
            error = "";
            forget = "";
        }
    }
    function rescan(): void {
        listener.sig(10);
    }

    Process {
        id: job
        property string pass: ""
        stdinEnabled: true
        stdout: StdioCollector {
            // wifi.sh prints only on failure: the line to show.
            onStreamFinished: {
                const msg = text.trim();
                root.error = msg;
                root.busy = "";
                if (msg === "") root.prompt = "";
            }
        }
        onStarted: {
            if (pass !== "") write(pass + "\n");
            pass = "";
        }
    }
    function run(args: list<string>, ssid: string, pass: string): void {
        if (job.running) return;
        busy = ssid;
        error = "";
        job.pass = pass;
        job.exec([Theme.script("wifi.sh")].concat(args));
    }

    function rowClick(ap: var): void {
        if (connecting) return;
        if (ap.saved && ap.uuid !== "") run(["connect-saved", ap.ssid, ap.uuid], ap.ssid, "");
        else if (ap.eap) settings();  // 802.1X needs identity and certificates
        else if (ap.sec) {
            prompt = prompt === ap.ssid ? "" : ap.ssid;
            error = "";
        } else run(["connect-open", ap.ssid], ap.ssid, "");
    }
    function connectPass(pass: string): void {
        if (pass === "") { error = "Enter the password."; return; }
        run(["connect-pass", prompt], prompt, pass);
    }
    // Right-click arms a saved row for three seconds; a second one forgets it.
    function rowForget(ap: var): void {
        if (!ap.saved) return;
        if (forget === ap.ssid) {
            forget = "";
            Quickshell.execDetached([Theme.script("wifi.sh"), "forget"].concat(String(ap.uuids).split(" ")));
        } else {
            forget = ap.ssid;
            disarm.restart();
        }
    }
    Timer {
        id: disarm
        interval: 3000
        onTriggered: root.forget = ""
    }

    function disconnect(): void {
        Quickshell.execDetached([Theme.script("wifi.sh"), "disconnect", d.conn.uuid]);
    }
    function setRadio(on: bool): void {
        radioWant = on ? "on" : "off";
        radioHold.restart();
        Quickshell.execDetached([Theme.script("wifi.sh"), "radio", radioWant]);
    }
    // The switch flips at once; after this NetworkManager's own state is the truth.
    Timer {
        id: radioHold
        interval: 1500
        onTriggered: root.radioWant = ""
    }
    onDChanged: if (radioWant !== "" && d.radio === (radioWant === "on")) radioWant = ""

    function settings(): void {
        Ui.close();
        Apps.run(["nm-connection-editor"], "");
    }

    Process {
        id: meteredJob
        command: [Theme.script("metered.sh"), "toggle"]
        onExited: root.meteredWant = ""
    }
    function toggleMetered(): void {
        if (meteredJob.running) return;
        meteredWant = d.metered.on ? "no" : "yes";
        meteredJob.running = true;
    }

    Process {
        id: vpnNeed
        command: [Theme.script("vpn-toggle.sh"), "need"]
        stdout: StdioCollector {
            onStreamFinished: root.vpnNeedsPassword = text.trim() === "password"
        }
    }
    Process {
        id: vpnJob
        property string feed: ""
        stdinEnabled: true
        stdout: StdioCollector {
            // vpn-toggle.sh up prints only on failure: the line to show.
            onStreamFinished: {
                const msg = text.trim();
                if (root.vpnStopping) return;
                root.vpnError = msg;
                if (msg === "") {
                    if (Ui.view === "vpn") Ui.view = "";
                } else root.vpnNeedsPassword = true;
            }
        }
        onStarted: {
            write(feed);
            feed = "";
        }
    }
    Process {
        id: vpnDown
        command: [Theme.script("vpn-toggle.sh"), "down"]
        onExited: root.vpnStopping = false
    }
    // The tile: on or connecting, a click takes it down; off, it opens the menu that asks for the code.
    function vpnClick(): void {
        if (d.vpn.state === "connected" || vpnJob.running) vpnStop();
        else Ui.setView("vpn");
    }
    function vpnAsk(): void {
        vpnError = "";
        if (!vpnNeed.running) vpnNeed.running = true;
    }
    function vpnConnect(code: string, password: string): void {
        if (vpnJob.running) return;
        vpnError = "";
        vpnJob.feed = code + "\n" + password + "\n";
        vpnJob.exec([Theme.script("vpn-toggle.sh"), "up"]);
    }
    function vpnStop(): void {
        if (vpnDown.running) return;
        vpnStopping = true;
        vpnError = "";
        vpnDown.running = true;
    }
    function vpnSettings(): void {
        Ui.close();
        Quickshell.execDetached([Theme.script("vpn.sh")]);
    }
}
