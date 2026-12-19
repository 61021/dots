import QtQuick
import Quickshell
import Quickshell.Wayland
import qs
import qs.services

// The controller's on-screen keyboard over the desktop. kw-pad-desktop (kw_pad_osk.py) owns the layout,
// the selected key, the suggestions and the typing (`kw set osk <json>`); OskCard draws it. It never
// takes keyboard focus, so what it types lands in the window underneath.
PanelWindow {
    id: win

    readonly property var osk: Vars.osk
    property bool mapped: false

    onOskChanged: {
        if (osk.open && !mapped) {
            screen = Hypr.focusedScreen();
            mapped = true;
        }
    }

    visible: mapped
    // Like the menus: top-anchored under the bar's exclusive zone, dropping out from under it.
    anchors.top: true
    implicitWidth: card.width
    implicitHeight: card.height + 12
    exclusiveZone: 0
    color: "transparent"
    WlrLayershell.namespace: "kw-osk"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

    OskCard {
        id: card
        osk: win.osk
        span: win.screen ? win.screen.width : 1440
        y: win.osk.open ? 6 : -6
        onHidden: win.mapped = false
    }
}
