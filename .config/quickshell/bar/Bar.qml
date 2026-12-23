import QtQuick
import Quickshell
import Quickshell.Wayland
import qs
import qs.components
import qs.services

// The floating top bar, one per monitor: workspaces left, clock centre (where
// the card rises to the screen edge), tray and status right. A click anywhere on it closes an open menu.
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

        Workspaces {
            id: workspaces
            anchors.left: parent.left
            anchors.leftMargin: 1
            anchors.verticalCenter: parent.verticalCenter
            monitor: bar.modelData.name
        }

        Row {
            anchors.right: parent.right
            anchors.rightMargin: 1
            anchors.verticalCenter: parent.verticalCenter

            // Right of the clock, before the tray (his pick 2026-12-20; it sat beside the workspaces).
            Activity {
                id: activity
                anchors.verticalCenter: parent.verticalCenter
                room: 188
            }
            Item { width: 10; height: 1; visible: activity.visible }
            Tray {
                anchors.verticalCenter: parent.verticalCenter
                rightPadding: 12.5   // the caret's ink sits ~2px inside its box: 14.5px of air to the divider, same as after it
            }

            // GNOME's privacy indicators: lit only while something watches or listens.
            Reveal {
                anchors.verticalCenter: parent.verticalCenter
                gap: 10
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
                gap: 10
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

    Crest {
        anchors.horizontalCenter: parent.horizontalCenter
        width: Ui.crestW + 2 * shoulder
    }

    // The strip above the chip, so a click with the pointer thrown to the top edge still lands.
    MouseArea {
        anchors.horizontalCenter: parent.horizontalCenter
        width: clock.width
        height: clock.y
        cursorShape: Qt.PointingHandCursor
        onClicked: clock.clicked()
    }

    Clock {
        id: clock
        anchors.horizontalCenter: parent.horizontalCenter
        y: 3
        onWidthChanged: Ui.crestW = width + 92
        Component.onCompleted: Ui.crestW = width + 92
    }
}
