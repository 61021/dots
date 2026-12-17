import QtQuick
import Quickshell
import Quickshell.Wayland
import qs
import qs.components
import qs.services

// The floating top bar, one per monitor: workspaces left, clock centre,
// tray and status right. A click anywhere on it closes an open menu.
PanelWindow {
    id: bar

    required property var modelData
    screen: modelData

    anchors {
        top: true
        left: true
        right: true
    }
    implicitHeight: 44
    exclusiveZone: 44
    color: "transparent"
    WlrLayershell.namespace: "kw-bar"
    WlrLayershell.layer: WlrLayer.Top

    MouseArea {
        anchors.fill: parent
        onPressed: Ui.close()
    }

    Rectangle {
        x: 18
        y: 8
        width: parent.width - 36
        height: 36
        radius: 12
        color: Theme.bg0
        border.color: Qt.rgba(1, 1, 1, 0.1)
        border.width: 1

        Workspaces {
            anchors.left: parent.left
            anchors.leftMargin: 1
            anchors.verticalCenter: parent.verticalCenter
            monitor: bar.modelData.name
        }

        Clock {
            anchors.centerIn: parent
        }

        Row {
            anchors.right: parent.right
            anchors.rightMargin: 1
            anchors.verticalCenter: parent.verticalCenter

            Tray {
                id: tray
                anchors.verticalCenter: parent.verticalCenter
                rightPadding: 7   // tray glyphs sit ~3px inside their box: 10px to the line by eye
            }

            // Sets the apps' tray apart from the system's own status.
            Item {
                visible: tray.implicitWidth > tray.leftPadding + tray.rightPadding
                anchors.verticalCenter: parent.verticalCenter
                width: 1 + 10
                height: 16
                Rectangle {
                    width: 1
                    height: parent.height
                    color: Theme.edge
                }
            }

            // GNOME's privacy indicators: lit only while something watches or listens.
            Reveal {
                anchors.verticalCenter: parent.verticalCenter
                shown: Sys.privacy.screen || Sys.privacy.cam || micLive.live
                Rectangle {
                    width: marks.implicitWidth + 20
                    height: 26
                    radius: 9
                    color: Theme.alpha(Theme.warning, 0.12)
                    Row {
                        id: marks
                        anchors.centerIn: parent
                        spacing: 8
                        Icon {
                            name: "screencast-warn"
                            visible: Sys.privacy.screen
                            Tip { text: "Your screen is being shared" }
                        }
                        Icon {
                            name: "video-camera-warn"
                            visible: Sys.privacy.cam
                            Tip { text: "Camera in use by " + Sys.privacy.cam_app }
                        }
                        Icon {
                            id: micLive
                            readonly property bool live: Audio.micApp !== "" && !Audio.micMuted
                            name: "microphone-warn"
                            visible: live
                            Tip { text: "Microphone in use by " + Audio.micApp }
                        }
                    }
                }
            }

            // Only while the default mic is muted: easy to miss on a call otherwise.
            Reveal {
                anchors.verticalCenter: parent.verticalCenter
                shown: Audio.micMuted
                Btn {
                    width: 36
                    height: 26
                    radius: 9
                    base: Theme.alpha(Theme.error, 0.14)
                    hoverTint: Theme.alpha(Theme.error, 0.08)
                    pressTint: Theme.alpha(Theme.error, 0.14)
                    tip: "Microphone is muted. Click to unmute."
                    onClicked: {
                        Ui.close();
                        Audio.unmuteMic();
                    }
                    Icon { anchors.centerIn: parent; name: "microphone-slash-alert" }
                }
            }

            Status {
                anchors.verticalCenter: parent.verticalCenter
            }
        }
    }
}
