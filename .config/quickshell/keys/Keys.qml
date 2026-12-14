import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import qs
import qs.components

// The keys sheet (Super+/): every bind on one grouped sheet over a dimmed
// screen, built from the live `hyprctl binds` by scripts/keys-data.py each time
// it opens. Any click or Escape closes it.
PanelWindow {
    id: win

    readonly property bool want: Ui.popup === "keys"
    property bool mapped: false
    property var cols: []

    onWantChanged: {
        if (want) {
            unmap.stop();
            job.running = true;
            mapped = true;
        } else unmap.restart();
    }
    Timer {
        id: unmap
        interval: Theme.menuOut + 30
        onTriggered: win.mapped = false
    }
    Process {
        id: job
        command: [Theme.script("keys-data.py")]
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
            NumberAnimation { duration: win.want ? Theme.menuIn : Theme.menuOut }
        }
        MouseArea {
            anchors.fill: parent
            acceptedButtons: Qt.AllButtons
            onClicked: Ui.close()
        }

        Rectangle {
            anchors.centerIn: parent
            anchors.verticalCenterOffset: (1 - dim.opacity) * 6
            width: sheet.implicitWidth + 60
            height: sheet.implicitHeight + 54
            radius: 16
            color: Theme.bg0
            border.width: 1
            border.color: Qt.rgba(1, 1, 1, 0.1)

            Row {
                id: sheet
                x: 30
                y: 26
                spacing: 36
                Repeater {
                    model: win.cols
                    Column {
                        id: col
                        required property var modelData
                        width: 236
                        spacing: 22
                        Repeater {
                            model: col.modelData.groups
                            Column {
                                id: group
                                required property var modelData
                                width: col.width
                                T {
                                    text: group.modelData.title
                                    font.pixelSize: 12
                                    font.styleName: "SemiBold"
                                    color: Theme.fg1
                                    bottomPadding: 6
                                }
                                Repeater {
                                    model: group.modelData.rows
                                    Item {
                                        id: bind
                                        required property var modelData
                                        width: group.width
                                        height: 30
                                        T {
                                            anchors.left: parent.left
                                            anchors.right: caps.left
                                            anchors.rightMargin: 14
                                            anchors.verticalCenter: parent.verticalCenter
                                            text: bind.modelData.desc
                                        }
                                        Row {
                                            id: caps
                                            anchors.right: parent.right
                                            anchors.verticalCenter: parent.verticalCenter
                                            spacing: 3
                                            Repeater {
                                                model: bind.modelData.keys
                                                Rectangle {
                                                    required property string modelData
                                                    readonly property bool sep: modelData === "or"
                                                    anchors.verticalCenter: parent.verticalCenter
                                                    width: cap.implicitWidth + (sep ? 6 : 12)
                                                    height: 20
                                                    radius: 5
                                                    color: sep ? "transparent" : Qt.rgba(1, 1, 1, 0.08)
                                                    T {
                                                        id: cap
                                                        anchors.centerIn: parent
                                                        text: parent.modelData
                                                        font.pixelSize: 11
                                                        font.styleName: parent.sep ? "Regular" : "Medium"
                                                        color: parent.sep ? Theme.fg1 : Theme.fg0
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
