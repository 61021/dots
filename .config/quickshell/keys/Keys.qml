import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import qs
import qs.components

// The keys sheet (Super+/): every bind on one grouped sheet over a dimmed
// screen, built from the live `hyprctl binds` by scripts/keys-data.py each time
// it opens. Popup "pad" (hold Back + X on the controller) shows the controller's buttons instead.
// Any press or key closes it, at once.
PanelWindow {
    id: win

    readonly property bool want: Ui.popup === "keys" || Ui.popup === "pad"
    property bool mapped: false
    property var cols: []
    // The controller sheet is read from the couch: a card over 90% of the screen, everything scaled up to fit.
    readonly property bool big: Ui.popup === "pad"
    readonly property real k: big && screen ? Math.min(screen.width * 0.8 / 1060, screen.height * 0.76 / 400) : 1

    // Closing is instant: the sheet goes the moment it is closed.
    onWantChanged: {
        if (want) {
            win.cols = [];
            job.command = Ui.popup === "pad" ? [Theme.script("keys-data.py"), "pad"] : [Theme.script("keys-data.py")];
            job.running = true;
        }
        mapped = want;
    }
    Process {
        id: job
        stdout: StdioCollector {
            onStreamFinished: { try { win.cols = JSON.parse(text); } catch (e) {} }
        }
    }

    screen: Ui.screen
    visible: mapped
    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"
    WlrLayershell.namespace: "kw-sheet"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: want ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

    Rectangle {
        id: dim
        anchors.fill: parent
        color: Qt.rgba(0, 0, 0, 0.62)
        opacity: win.want && win.backingWindowVisible ? 1 : 0
        focus: true
        Keys.onPressed: event => {
            if (!event.isAutoRepeat) Ui.close();
        }
        Behavior on opacity {
            id: fade
            NumberAnimation { duration: fade.targetValue > 0 ? Theme.menuIn : 0 }
        }
        MouseArea {
            anchors.fill: parent
            acceptedButtons: Qt.AllButtons
            onPressed: Ui.close()
        }

        Rectangle {
            anchors.centerIn: parent
            anchors.verticalCenterOffset: (1 - dim.opacity) * 6
            width: win.big ? parent.width * 0.9 : sheet.implicitWidth + 60
            height: win.big ? parent.height * 0.9 : sheet.implicitHeight + 54
            radius: win.big ? 28 : 16
            color: Theme.bg0
            border.width: 1
            border.color: Qt.rgba(1, 1, 1, 0.1)

            Row {
                id: sheet
                x: win.big ? (parent.width - implicitWidth) / 2 : 30
                y: win.big ? (parent.height - implicitHeight) / 2 : 26
                spacing: 36 * win.k
                Repeater {
                    model: win.cols
                    Column {
                        id: col
                        required property var modelData
                        width: 270 * win.k
                        spacing: 22 * win.k
                        Repeater {
                            model: col.modelData.groups
                            Column {
                                id: group
                                required property var modelData
                                width: col.width
                                T {
                                    text: group.modelData.title
                                    font.pixelSize: 12 * win.k
                                    font.styleName: "SemiBold"
                                    color: Theme.fg1
                                    bottomPadding: 6 * win.k
                                }
                                Repeater {
                                    model: group.modelData.rows
                                    Item {
                                        id: bind
                                        required property var modelData
                                        // A second way in goes on its own line, so the label keeps its room.
                                        readonly property var combos: {
                                            const at = modelData.keys.indexOf("or");
                                            return at < 0 ? [modelData.keys] : [modelData.keys.slice(0, at), modelData.keys.slice(at + 1)];
                                        }
                                        width: group.width
                                        height: (30 + (combos.length - 1) * 24) * win.k
                                        T {
                                            anchors.left: parent.left
                                            anchors.right: caps.left
                                            anchors.rightMargin: 14 * win.k
                                            height: 30 * win.k
                                            verticalAlignment: Text.AlignVCenter
                                            font.pixelSize: 13 * win.k
                                            text: bind.modelData.desc
                                        }
                                        Column {
                                            id: caps
                                            anchors.right: parent.right
                                            y: 5 * win.k
                                            spacing: 4 * win.k
                                            Repeater {
                                                model: bind.combos
                                                Row {
                                                    id: combo
                                                    required property var modelData
                                                    anchors.right: parent.right
                                                    spacing: 3 * win.k
                                                    Repeater {
                                                        model: combo.modelData
                                                        Rectangle {
                                                            required property string modelData
                                                            width: cap.implicitWidth + 12 * win.k
                                                            height: 20 * win.k
                                                            radius: 5 * win.k
                                                            color: Qt.rgba(1, 1, 1, 0.08)
                                                            T {
                                                                id: cap
                                                                anchors.centerIn: parent
                                                                text: parent.modelData
                                                                font.pixelSize: 11 * win.k
                                                                font.styleName: "Medium"
                                                                color: Theme.fg0
                                                            }
                                                        }
                                                    }
                                                }
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
