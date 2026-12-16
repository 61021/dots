import QtQuick
import Quickshell
import qs
import qs.components
import qs.services

// One pill per workspace up to the highest used one, with its windows' icons. A
// single highlight slides and resizes to the active one; a faint plus at the
// end opens the next free workspace.
Rectangle {
    id: root

    required property string monitor

    readonly property var mine: Hypr.ws.filter(w => w.monitor === monitor)
    readonly property int activeId: Hypr.activeOn(monitor)
    // The visible workspace always has a pill, even before the script lists it,
    // and every free workspace below the highest one shows as an empty pill, so
    // a window on 3 shows 1 and 2 too. Docked, only this monitor's own ids.
    readonly property var ids: {
        const used = mine.map(w => w.id);
        if (activeId > 0 && !used.includes(activeId)) used.push(activeId);
        if (used.length === 0) return [];
        const top = Math.max(...used);
        const others = Hypr.ws.filter(w => w.monitor !== monitor).map(w => w.id);
        const pool = Hypr.bound[monitor] ?? Array.from({ length: top }, (_, i) => i + 1);
        return pool.filter(i => i <= top && (used.includes(i) || !others.includes(i))).sort((a, b) => a - b);
    }
    readonly property int next: Hypr.next[monitor] ?? 0

    readonly property int pillH: 28
    readonly property int gap: 3
    function pillW(id: int): real {
        const w = Hypr.byId[id];
        const n = w ? w.icons.length : 0;
        return 16 + Math.max(22, n * 16 + Math.max(n - 1, 0) * 5);
    }
    readonly property real listW: {
        let x = 0;
        for (const id of ids) x += pillW(id) + gap;
        return Math.max(0, x - gap);
    }
    readonly property real hlX: {
        let x = 0;
        for (const id of ids) {
            if (id === activeId) break;
            x += pillW(id) + gap;
        }
        return x;
    }

    color: Qt.rgba(1, 1, 1, 0.04)
    radius: 11
    implicitHeight: pillH + 6
    implicitWidth: 6 + listW + (next > 0 ? gap + 38 : 0)
    Behavior on implicitWidth {
        enabled: settle.done
        NumberAnimation { duration: Theme.expand; easing.type: Easing.BezierSpline; easing.bezierCurve: Theme.out }
    }
    // No slide-in from the left edge on the first frame.
    Timer {
        id: settle
        property bool done: false
        interval: 400
        running: true
        onTriggered: done = true
    }

    MouseArea {
        anchors.fill: parent
        onWheel: wheel => Hypr.step(wheel.angleDelta.y > 0 ? -1 : 1)
    }

    Rectangle {
        x: 3 + root.hlX
        y: 3
        width: root.activeId >= 0 ? root.pillW(root.activeId) : 38
        height: root.pillH
        radius: 8
        visible: root.activeId >= 0
        color: Theme.alpha(Theme.accent, 0.14)
        border.color: Theme.alpha(Theme.accent, 0.25)
        border.width: 1
        Behavior on x {
            enabled: settle.done
            NumberAnimation { duration: Theme.expand; easing.type: Easing.BezierSpline; easing.bezierCurve: Theme.out }
        }
        Behavior on width {
            enabled: settle.done
            NumberAnimation { duration: Theme.expand; easing.type: Easing.BezierSpline; easing.bezierCurve: Theme.out }
        }
    }

    ListView {
        id: list
        x: 3
        y: 3
        width: root.listW
        height: root.pillH
        orientation: ListView.Horizontal
        spacing: root.gap
        interactive: false
        model: ScriptModel { values: root.ids }

        delegate: Btn {
            id: pill
            required property int modelData
            readonly property var w: Hypr.byId[modelData] ?? ({ icons: [], urgent: false })
            readonly property bool active: modelData === root.activeId
            readonly property bool urgent: w.urgent && !active

            width: root.pillW(modelData)
            height: root.pillH
            radius: 8
            base: urgent ? Theme.alpha(Theme.error, 0.16) : "transparent"
            border.color: urgent ? Theme.alpha(Theme.error, 0.35) : "transparent"
            border.width: 1
            hoverTint: Qt.rgba(1, 1, 1, active ? 0 : 0.08)
            onClicked: {
                Ui.close();
                Hypr.focus(modelData);
            }
            Behavior on width {
                NumberAnimation { duration: Theme.expand; easing.type: Easing.BezierSpline; easing.bezierCurve: Theme.out }
            }

            Row {
                anchors.centerIn: parent
                spacing: 5
                Repeater {
                    model: pill.w.icons
                    Icon {
                        required property string modelData
                        path: modelData
                        size: 16
                        opacity: pill.active || pill.urgent ? 1 : 0.55
                        Behavior on opacity { NumberAnimation { duration: Theme.fast } }
                    }
                }
            }
            // An empty workspace: a small hollow screen where the icons would sit.
            Rectangle {
                anchors.centerIn: parent
                visible: pill.w.icons.length === 0
                width: 14
                height: 10
                radius: 3
                color: "transparent"
                border.width: 1.5
                border.color: pill.active ? Theme.accent : Theme.fg1
                opacity: pill.active ? 1 : 0.55
            }
        }

        add: Transition {
            NumberAnimation { property: "opacity"; from: 0; to: 1; duration: Theme.fast }
            NumberAnimation { property: "scale"; from: 0.9; to: 1; duration: Theme.expand; easing.type: Easing.BezierSpline; easing.bezierCurve: Theme.out }
        }
        remove: Transition {
            NumberAnimation { property: "opacity"; to: 0; duration: 120 }
        }
        displaced: Transition {
            NumberAnimation { properties: "x"; duration: Theme.expand; easing.type: Easing.BezierSpline; easing.bezierCurve: Theme.out }
            NumberAnimation { property: "opacity"; to: 1; duration: Theme.fast }
            NumberAnimation { property: "scale"; to: 1; duration: Theme.fast }
        }
    }

    // GNOME's spare workspace: hidden while this monitor already sits on an empty one.
    Btn {
        id: plus
        x: 3 + root.listW + root.gap
        y: 3
        width: 38
        height: root.pillH
        radius: 8
        visible: opacity > 0
        opacity: root.next > 0 ? 1 : 0
        hoverTint: Qt.rgba(1, 1, 1, 0.08)
        tip: "New workspace"
        onClicked: {
            Ui.close();
            if (root.next > 0) Hypr.focus(root.next);
        }
        Behavior on opacity { NumberAnimation { duration: Theme.fast } }
        Behavior on x {
            enabled: settle.done
            NumberAnimation { duration: Theme.expand; easing.type: Easing.BezierSpline; easing.bezierCurve: Theme.out }
        }
        Icon {
            anchors.centerIn: parent
            name: "plus"
            size: 11
            opacity: plus.hovered ? 0.85 : 0.3
            Behavior on opacity { NumberAnimation { duration: Theme.fast } }
        }
    }
}
