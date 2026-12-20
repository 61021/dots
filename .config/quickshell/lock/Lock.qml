import QtQuick
import QtQuick.Effects
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Services.Pam
import qs
import qs.components
import qs.osk
import qs.services

// The lock screen (`kw lock`, through ~/.local/bin/kw-lock; hyprlock stays as its fallback). It looks
// like the old hyprlock one and adds the controller keyboard: kw-pad-desktop sees the marker file,
// keeps driving while locked, and turns suggestions and word learning off so the password is never kept.
Scope {
    id: root

    readonly property string marker: Quickshell.env("XDG_RUNTIME_DIR") + "/kw-locked"
    readonly property string sound: Quickshell.env("HOME") + "/.local/bin/kw-sound"
    property bool busy: false
    property bool failed: false
    property string pending: ""

    signal cleared

    PersistentProperties {
        id: sessionAuth
        reloadableId: "kw-lock-auth"
        property bool verified: false
    }

    function lock(): void {
        if (sessionLock.locked) return;
        failed = false;
        cleared();
        Quickshell.execDetached(["touch", marker]);
        Quickshell.execDetached([sound, "service-logout"]);
        sessionLock.locked = true;
    }
    function lockState(): string {
        return sessionLock.secure ? "secure" : sessionLock.locked ? "locking" : "open";
    }
    function submit(text: string): void {
        if (busy || text === "") return;
        pending = text;
        busy = true;
        failed = false;
        if (!pam.start()) fail();
    }
    function fail(): void {
        pending = "";
        busy = false;
        failed = true;
        cleared();
    }
    function padUnlock(): void {
        if (!sessionAuth.verified || !sessionLock.secure) return;
        if (pam.active) pam.abort();
        unlock();
    }
    function unlock(): void {
        pending = "";
        busy = false;
        sessionLock.locked = false;
        Quickshell.execDetached(["rm", "-f", marker]);
        Quickshell.execDetached([sound, "service-login"]);
    }

    PamContext {
        id: pam
        // /etc/pam.d/hyprlock: auth include login.
        config: "hyprlock"
        onPamMessage: {
            if (responseRequired) {
                respond(root.pending);
                root.pending = "";
            }
        }
        onCompleted: result => {
            if (result !== PamResult.Success) return root.fail();
            sessionAuth.verified = true;
            root.unlock();
        }
        onError: root.fail()
    }

    // Lock at once after a shell restart while locked (a crash: Hyprland keeps the session locked and lets
    // a new locker take over, misc.allow_session_lock_restore), and after greetd's boot autologin, which
    // leaves $XDG_RUNTIME_DIR/kw-autologin (/etc/greetd/config.toml) for this one start only.
    Process {
        running: true
        command: ["sh", "-c", "test -e \"$1\" && exit 0; rm \"$XDG_RUNTIME_DIR/kw-autologin\" 2>/dev/null", "sh", root.marker]
        onExited: code => { if (code === 0) root.lock(); }
    }

    WlSessionLock {
        id: sessionLock

        WlSessionLockSurface {
            id: surface
            color: "black"

            // After a suspend the password field once lost the keyboard and typing went nowhere (2026-12-20,
            // no PAM attempt reached it): take the focus back every second while locked, on a click anywhere,
            // and on any key that lands elsewhere on the surface. Logs focus changes, never the text.
            Timer {
                interval: 1000
                repeat: true
                running: sessionLock.locked
                onTriggered: if (!input.activeFocus) {
                    console.log("lock: password field had no focus, taking it back");
                    input.forceActiveFocus();
                }
            }
            MouseArea {
                anchors.fill: parent
                onPressed: mouse => { input.forceActiveFocus(); mouse.accepted = false; }
            }

            Image {
                anchors.fill: parent
                source: "file://" + Quickshell.env("HOME") + "/.cache/current-wallpaper"
                fillMode: Image.PreserveAspectCrop
                asynchronous: true
                cache: false
            }
            // A black veil at 18%: the picture at 82% brightness, as hyprlock had it.
            Rectangle {
                anchors.fill: parent
                color: Qt.rgba(0, 0, 0, 0.18)
            }

            Item {
                id: words
                anchors.fill: parent
                layer.enabled: true
                layer.effect: MultiEffect {
                    shadowEnabled: true
                    shadowColor: Qt.rgba(0, 0, 0, 0.7)
                    shadowBlur: 0.6
                    shadowVerticalOffset: 1
                    shadowHorizontalOffset: 0
                }

                T {
                    id: clock
                    anchors.horizontalCenter: parent.horizontalCenter
                    y: 40
                    color: Theme.fgHi
                    font.pixelSize: 76
                    font.styleName: "SemiBold"
                    tnum: true
                    text: Qt.formatTime(now.date, "h:mm")
                }
                T {
                    anchors.horizontalCenter: parent.horizontalCenter
                    anchors.top: clock.bottom
                    anchors.topMargin: 2
                    color: Theme.fg0
                    font.pixelSize: 17
                    font.styleName: "Medium"
                    text: Qt.formatDate(now.date, "dddd d MMMM")
                }
                T {
                    anchors.left: parent.left
                    anchors.bottom: parent.bottom
                    anchors.margins: 32
                    anchors.bottomMargin: 24
                    color: Theme.fgHi
                    font.pixelSize: 13
                    font.styleName: "Bold"
                    font.letterSpacing: 4
                    text: "KW"
                }
                T {
                    anchors.right: parent.right
                    anchors.bottom: parent.bottom
                    anchors.margins: 32
                    anchors.bottomMargin: 24
                    color: Theme.fgHi
                    font.pixelSize: 13
                    font.styleName: "Medium"
                    text: "Memento Mori"
                }
                T {
                    anchors.horizontalCenter: parent.horizontalCenter
                    anchors.bottom: parent.bottom
                    anchors.bottomMargin: 24
                    visible: !Vars.osk.open
                    color: Theme.fg0
                    font.pixelSize: 13
                    text: sessionAuth.verified ? "Hold Home on your controller to unlock" : "Password required · Y opens the keyboard"
                }
            }

            SystemClock {
                id: now
                precision: SystemClock.Minutes
            }

            // Hidden until the first key, like hyprlock's.
            Rectangle {
                id: field
                readonly property bool shown: input.text !== "" || root.busy || root.failed || Vars.osk.open
                anchors.horizontalCenter: parent.horizontalCenter
                anchors.bottom: parent.bottom
                anchors.bottomMargin: 96
                width: 280
                height: 44
                radius: 12
                color: Qt.rgba(10 / 255, 10 / 255, 10 / 255, 0.6)
                border.width: 1
                border.color: root.failed ? Theme.error : Theme.borderSoft
                opacity: shown ? 1 : 0
                Behavior on opacity { NumberAnimation { duration: Theme.fast } }

                TextInput {
                    id: input
                    anchors.fill: parent
                    anchors.leftMargin: 16
                    anchors.rightMargin: 16
                    verticalAlignment: TextInput.AlignVCenter
                    horizontalAlignment: TextInput.AlignHCenter
                    echoMode: TextInput.Password
                    passwordCharacter: "●"
                    color: Theme.fgHi
                    font.family: Theme.font
                    font.pixelSize: 15
                    font.letterSpacing: 2
                    clip: true
                    focus: true
                    enabled: !root.busy
                    onTextChanged: if (text !== "") root.failed = false
                    onAccepted: root.submit(text)
                    Keys.onEscapePressed: text = ""
                    onActiveFocusChanged: console.log("lock: password field focus " + activeFocus)
                    Component.onCompleted: forceActiveFocus()
                    Connections {
                        target: root
                        function onCleared() { input.text = ""; }
                    }
                }
                Spinner {
                    anchors.right: parent.right
                    anchors.rightMargin: 14
                    anchors.verticalCenter: parent.verticalCenter
                    visible: root.busy
                }
            }
            T {
                anchors.horizontalCenter: parent.horizontalCenter
                anchors.top: field.bottom
                anchors.topMargin: 10
                visible: root.failed
                color: Theme.error
                font.pixelSize: 13
                font.styleName: "Medium"
                text: "Wrong password, try again"
            }

            OskCard {
                anchors.horizontalCenter: parent.horizontalCenter
                anchors.bottom: field.top
                anchors.bottomMargin: 20
                osk: Vars.osk
                span: surface.width
                visible: opacity > 0
            }
        }
    }
}
