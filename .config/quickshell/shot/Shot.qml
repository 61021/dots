import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import qs
import qs.services

// Screenshots: ~/.local/bin/kw-shot takes the still the moment the key is pressed and saves the result
// to the clipboard and ~/stuff/screenshots; this window is everything between the two.
PanelWindow {
    id: win

    readonly property string tool: Quickshell.env("HOME") + "/.local/bin/kw-shot"
    property bool busy: false
    property bool closing: false

    function open(quick: bool): void {
        if (busy) return;
        busy = true;
        closing = false;
        const target = Hypr.focusedScreen();
        screen = target;
        view.quick = quick;
        still.command = [tool, "still", target.name];
        still.running = true;
    }
    function close(): void {
        if (view.picture !== "") Quickshell.execDetached([tool, "drop", view.picture]);
        done();
    }
    function done(): void {
        busy = false;
        closing = false;
        view.reset();
        view.picture = "";
    }
    function state(): string {
        return busy ? view.phase + (view.ready ? "" : " loading") : "closed";
    }

    Process {
        id: still
        stdout: StdioCollector { id: found }
        onExited: code => {
            let got = null;
            try { got = JSON.parse(found.text); } catch (e) {}
            if (code || !got) {
                console.warn("shot: no picture of the screen");
                win.done();
                return;
            }
            Ui.close();
            view.windows = got.windows;
            view.picture = got.picture;
            view.start(got.pointer);
        }
    }

    // Not `&& view.ready`: the picture does not load in a window that was never shown.
    visible: busy && view.picture !== ""
    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"
    WlrLayershell.namespace: "kw-shot"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: busy && !closing ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
    // While the shutter blinks, clicks already go to what is under it.
    mask: closing ? nothing : null
    Region { id: nothing }

    ShotView {
        id: view
        anchors.fill: parent
        opacity: ready ? 1 : 0
        onFailedChanged: if (failed) win.close()
        onCancelled: win.close()
        onSaved: (source, crop) => {
            win.closing = true;
            if (source !== "") Quickshell.execDetached([win.tool, "save", source, crop, picture]);
            else console.warn("shot: could not read the marked picture");
        }
        onFinished: win.done()
    }
}
