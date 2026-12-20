import QtQuick
import Quickshell
import Quickshell.Io
import qs.core
pragma Singleton

Singleton {
    id: root

    property bool hasBattery: false
    property string batteryDir: ""
    property int percent: 100
    property bool charging: true
    property string status: "AC"
    property real powerDrawWatts: 0
    property real capacityWh: 0
    property int healthPercent: 100
    property string activeProfile: "balanced"
    property bool isPopupOpen: false

    function setProfile(profileName) {
        if (!profileName || profileName === "")
            return ;

        root.activeProfile = profileName;
        profileSetProc.command = ["powerprofilesctl", "set", profileName];
        profileSetProc.running = false;
        profileSetProc.running = true;
    }

    function refreshProfile() {
        if (!profileGetProc.running)
            profileGetProc.running = true;

    }

    function togglePopup() {
        root.isPopupOpen = !root.isPopupOpen;
        if (root.isPopupOpen) {
            refreshBattery();
            refreshPowerDraw();
            refreshProfile();
        }
    }

    function getBatteryIcon(isVertical) {
        if (isVertical) {
            if (root.charging)
                return "battery_charging_full";

            if (root.percent <= 10)
                return "battery_alert";
            else if (root.percent <= 20)
                return "battery_1_bar";
            else if (root.percent <= 35)
                return "battery_2_bar";
            else if (root.percent <= 50)
                return "battery_3_bar";
            else if (root.percent <= 65)
                return "battery_4_bar";
            else if (root.percent <= 80)
                return "battery_5_bar";
            else if (root.percent <= 95)
                return "battery_6_bar";
            else
                return "battery_full";
        }
        if (root.charging)
            return "battery_android_bolt";

        if (root.percent <= 10)
            return "battery_android_alert";
        else if (root.percent <= 20)
            return "battery_android_1";
        else if (root.percent <= 35)
            return "battery_android_2";
        else if (root.percent <= 50)
            return "battery_android_3";
        else if (root.percent <= 65)
            return "battery_android_4";
        else if (root.percent <= 80)
            return "battery_android_5";
        else if (root.percent <= 95)
            return "battery_android_6";
        else
            return "battery_android_full";
    }

    function updateHealth() {
        if (!root.hasBattery)
            return ;

        const full = parseInt(String(batEnergyFull.text()).trim(), 10);
        const design = parseInt(String(batEnergyDesign.text()).trim(), 10);
        if (!isNaN(full) && full > 0) {
            root.capacityWh = Math.round((full / 1e+06) * 10) / 10;
            if (!isNaN(design) && design > 0)
                root.healthPercent = Math.min(100, Math.round((full / design) * 100));

        }
    }

    function refreshPowerDraw() {
        if (root.hasBattery && !powerNowProc.running)
            powerNowProc.running = true;

    }

    function refreshBattery() {
        if (!root.hasBattery || root.batteryDir === "")
            return ;

        batCapacity.reload();
        const capText = String(batCapacity.text()).trim();
        const val = parseInt(capText, 10);
        if (!isNaN(val))
            root.percent = val;

        batStatus.reload();
        const st = String(batStatus.text()).trim();
        if (st.length > 0) {
            root.status = st;
            root.charging = (st === "Charging" || st === "Full" || st === "Not charging");
        }
    }

    Component.onCompleted: {
        detectBatteryProc.running = true;
        refreshProfile();
    }

    Process {
        id: detectBatteryProc

        running: false
        command: ["sh", "-c", 'for d in /sys/class/power_supply/*; do [ -d "$d" ] || continue; if [ -f "$d/type" ] && [ "$(cat "$d/type" 2>/dev/null)" = "Battery" ] && [ -f "$d/capacity" ]; then echo "$d"; exit 0; fi; done']

        stdout: StdioCollector {
            onStreamFinished: {
                const found = String(this.text || "").trim();
                Qt.callLater(() => {
                    if (found.length > 0) {
                        root.batteryDir = found;
                        root.hasBattery = true;
                        root.refreshBattery();
                        batEnergyFull.reload();
                        batEnergyDesign.reload();
                        root.updateHealth();
                    } else {
                        root.batteryDir = "";
                        root.hasBattery = false;
                        root.status = "AC";
                        root.charging = true;
                    }
                });
            }
        }
    }

    Timer {
        id: pollTimer

        interval: 10000
        running: root.hasBattery
        repeat: true
        onTriggered: root.refreshBattery()
    }

    FileView {
        id: batCapacity

        path: root.hasBattery ? (root.batteryDir + "/capacity") : ""
        onLoaded: {
            const val = parseInt(String(batCapacity.text()).trim(), 10);
            if (!isNaN(val))
                root.percent = val;
        }
        onLoadFailed: () => {
        }
    }

    FileView {
        id: batStatus

        path: root.hasBattery ? (root.batteryDir + "/status") : ""
        onLoaded: {
            const st = String(batStatus.text()).trim();
            if (st.length > 0) {
                root.status = st;
                root.charging = (st === "Charging" || st === "Full" || st === "Not charging");
            }
        }
        onLoadFailed: () => {
        }
    }

    Process {
        id: powerNowProc

        running: false
        command: ["sh", "-c", 'd="$1"; [ -n "$d" ] || { echo 0; exit 0; }; cat "$d/power_now" 2>/dev/null || (c=$(cat "$d/current_now" 2>/dev/null) && v=$(cat "$d/voltage_now" 2>/dev/null) && [ -n "$c" ] && [ -n "$v" ] && awk -v c="$c" -v v="$v" "BEGIN { print (c*v)/1000000000000 }") || echo 0', "power-now", root.batteryDir]

        stdout: SplitParser {
            onRead: (data) => {
                const val = parseFloat(String(data).trim());
                if (!isNaN(val) && val > 0) {
                    if (val > 1000)
                        root.powerDrawWatts = Math.round((val / 1e+06) * 10) / 10;
                    else
                        root.powerDrawWatts = Math.round(val * 10) / 10;
                } else {
                    root.powerDrawWatts = 0;
                }
            }
        }

    }

    FileView {
        id: batEnergyFull

        path: root.hasBattery ? (root.batteryDir + "/energy_full") : ""
        onLoaded: root.updateHealth()
        onLoadFailed: () => {
        }
    }

    FileView {
        id: batEnergyDesign

        path: root.hasBattery ? (root.batteryDir + "/energy_full_design") : ""
        onLoaded: root.updateHealth()
        onLoadFailed: () => {
        }
    }

    Process {
        id: profileGetProc

        running: false
        command: ["sh", "-c", "command -v powerprofilesctl >/dev/null 2>&1 && powerprofilesctl get || true"]

        stdout: SplitParser {
            onRead: (data) => {
                const p = String(data).trim();
                if (p.length > 0)
                    root.activeProfile = p;

            }
        }

    }

    Process {
        id: profileSetProc

        running: false
        onExited: (exitCode) => {
            if (exitCode === 0)
                root.refreshProfile();

        }
    }

}
