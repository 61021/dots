import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Widgets
import qs
import qs.components
import qs.services

// Banners, top centre under the clock: up to four, newest at the bottom. The
// surface keeps one size (a resizing layer gets stretched while it settles);
// only the banners take input, the rest lets clicks through.
PanelWindow {
    id: win

    property bool mapped: false
    readonly property bool want: Notifs.toasts.length > 0
    onWantChanged: {
        if (want) {
            unmap.stop();
            mapped = true;
        } else unmap.restart();
    }
    Timer {
        id: unmap
        interval: 300
        onTriggered: win.mapped = false
    }

    screen: Notifs.screen
    visible: mapped
    anchors.top: true
    margins.top: 10
    exclusiveZone: 0
    implicitWidth: 360
    implicitHeight: 520
    color: "transparent"
    WlrLayershell.namespace: "kw-toasts"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
    mask: Region { item: list.contentItem }

    ListView {
        id: list
        width: parent.width
        height: parent.height
        spacing: 8
        interactive: false
        model: ScriptModel { values: Notifs.toasts }

        delegate: Rectangle {
            id: toast
            required property var modelData
            readonly property var e: modelData
            readonly property var mark: Notifs.icon(e)
            // A banner outlives its notification for the length of its fade.
            readonly property string summary: e ? e.summary : ""
            readonly property string body: e ? e.body : ""
            readonly property bool critical: e ? e.critical : false
            readonly property var actions: e ? e.actions : []
            // Over a fullscreen game: the title alone, as wide as it needs.
            readonly property bool compact: e ? e.compact : false

            x: (list.width - width) / 2
            width: compact ? Math.min(list.width, words.x + title.implicitWidth + 14) : list.width
            height: compact ? 36 : Math.max(44, words.implicitHeight + 24)
            radius: 14
            color: Theme.bg0
            border.width: 1
            border.color: critical ? Theme.alpha(Theme.error, 0.4) : Qt.rgba(1, 1, 1, 0.1)

            HoverHandler {
                id: hover
                onHoveredChanged: if (toast.e) toast.e.hovered = hovered
            }
            MouseArea {
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                acceptedButtons: Qt.LeftButton | Qt.RightButton
                onClicked: mouse => {
                    if (mouse.button === Qt.LeftButton) Notifs.activate(toast.e);
                    else Notifs.hide(toast.e);
                }
            }

            ClippingRectangle {
                id: glyph
                x: 14
                y: toast.compact ? 8 : 12
                width: 20
                height: 20
                radius: toast.mark.photo ? 5 : 0
                color: "transparent"
                Icon {
                    anchors.fill: parent
                    name: toast.mark.name
                    path: toast.mark.path
                    size: 20
                }
            }
            Column {
                id: words
                x: 14 + 20 + 12
                y: toast.compact ? (toast.height - title.implicitHeight) / 2 : 12
                width: parent.width - x - 14 - (hover.hovered && !toast.compact ? 18 : 0)
                spacing: 3
                T {
                    id: title
                    width: parent.width
                    text: toast.summary
                    textFormat: Text.PlainText
                    color: Theme.fgHi
                    font.styleName: "SemiBold"
                }
                T {
                    width: parent.width
                    visible: toast.body !== "" && !toast.compact
                    text: toast.body
                    textFormat: Text.PlainText
                    color: Theme.fg1
                    wrapMode: Text.Wrap
                    maximumLineCount: 2
                }
                Row {
                    visible: toast.actions.length > 0 && !toast.compact
                    topPadding: 4
                    spacing: 6
                    Repeater {
                        model: toast.actions.slice(0, 3)
                        Btn {
                            required property var modelData
                            width: Math.min((words.width - 12) / Math.min(3, toast.actions.length || 1), label.implicitWidth + 20)
                            height: 24
                            radius: 8
                            base: Theme.bg1
                            border.width: 1
                            border.color: Theme.borderSoft
                            onClicked: Notifs.invoke(toast.e, modelData)
                            T { id: label; anchors.centerIn: parent; width: parent.width - 12; horizontalAlignment: Text.AlignHCenter; textFormat: Text.PlainText; text: parent.modelData.text; font.pixelSize: 12 }
                        }
                    }
                }
            }
            IconBtn {
                anchors.right: parent.right
                anchors.rightMargin: 8
                y: 8
                icon: "x"
                opacity: hover.hovered && !toast.compact ? 1 : 0
                visible: opacity > 0
                tip: "Dismiss"
                onClicked: Notifs.dismiss(toast.e)
                Behavior on opacity { NumberAnimation { duration: Theme.fast } }
            }
        }

        // A short drop in with a fade, a short lift out, like the menus.
        add: Transition {
            NumberAnimation { property: "opacity"; from: 0; to: 1; duration: Theme.menuIn }
            NumberAnimation { property: "y"; from: ViewTransition.destination.y - 8; duration: Theme.menuIn; easing.type: Easing.BezierSpline; easing.bezierCurve: Theme.out }
        }
        remove: Transition {
            NumberAnimation { property: "opacity"; to: 0; duration: Theme.menuOut }
        }
        displaced: Transition {
            NumberAnimation { property: "y"; duration: Theme.expand; easing.type: Easing.BezierSpline; easing.bezierCurve: Theme.out }
            NumberAnimation { property: "opacity"; to: 1; duration: Theme.fast }
        }
    }
}
