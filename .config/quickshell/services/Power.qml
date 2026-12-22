pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.UPower

// The laptop battery (UPower) and the power profile (power-profiles-daemon).
Singleton {
    id: root

    readonly property UPowerDevice bat: UPower.displayDevice
    readonly property bool present: bat && bat.ready && bat.isPresent
    readonly property int percent: present ? Math.round(bat.percentage * 100) : -1
    readonly property bool charging: present && (bat.state === UPowerDeviceState.Charging || bat.state === UPowerDeviceState.FullyCharged)
    // On a charger that keeps up: charging, full, or held at the charge cap.
    readonly property bool plugged: charging || (present && bat.state === UPowerDeviceState.PendingCharge)
    // charging | critical (<= 10) | low (<= 25) | ok
    readonly property string level: !present ? "ok" : charging ? "charging" : percent <= 10 ? "critical" : percent <= 25 ? "low" : "ok"
    readonly property string icon: !present ? "plug" : charging ? "battery-charging" : percent <= 10 ? "battery-warning" : percent <= 25 ? "battery-low" : fill <= 0.5 ? "battery-medium" : fill < 1 ? "battery-high" : "battery-full"
    readonly property string label: present ? percent + "%" : "AC"
    // The charge cap (80, lower in TV mode) is as full as the battery gets, so gauges fill to it.
    readonly property int limit: Math.max(1, Math.min(100, parseInt(cap.text()) || 100))
    readonly property real fill: present ? Math.max(0, Math.min(1, percent / limit)) : 0
    FileView {
        id: cap
        path: "/sys/class/power_supply/" + (root.bat?.nativePath || "BAT1") + "/charge_control_end_threshold"
        blockLoading: true
        printErrors: false
    }
    // sysfs sends no change events: re-read when the charge moves and now and then (TV mode sets it).
    onPercentChanged: cap.reload()
    function refreshLimit(): void { cap.reload(); }
    Timer { interval: 60000; running: true; repeat: true; onTriggered: cap.reload() }
    readonly property int health: present && bat.healthSupported ? Math.round(bat.healthPercentage) : 0
    readonly property string status: {
        if (!present) return "On AC power";
        switch (bat.state) {
        case UPowerDeviceState.Charging: return "Charging";
        case UPowerDeviceState.Discharging: return "Discharging";
        case UPowerDeviceState.FullyCharged: return "Full";
        case UPowerDeviceState.PendingCharge: return percent >= limit ? "Plugged in, held at " + percent + "%" : "Plugged in, not charging";
        default: return "";
        }
    }
    readonly property string time: {
        if (!present) return "";
        const s = bat.state === UPowerDeviceState.Discharging ? bat.timeToEmpty : bat.state === UPowerDeviceState.Charging ? bat.timeToFull : 0;
        const m = Math.round(s / 60);
        if (m <= 0) return "";
        const tail = bat.state === UPowerDeviceState.Discharging ? " to empty" : " to full";
        return (m >= 60 ? Math.floor(m / 60) + "h " + (m % 60) + "m" : m + "m") + tail;
    }

    // "performance" | "balanced" | "power-saver"
    readonly property string profile: PowerProfiles.profile === PowerProfile.Performance ? "performance" : PowerProfiles.profile === PowerProfile.PowerSaver ? "power-saver" : "balanced"
    function setProfile(name: string): void {
        PowerProfiles.profile = name === "performance" ? PowerProfile.Performance : name === "power-saver" ? PowerProfile.PowerSaver : PowerProfile.Balanced;
    }
}
