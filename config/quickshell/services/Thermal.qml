import QtQuick
import Quickshell
import Quickshell.Io
import qs.core
import qs.features
pragma Singleton

Singleton {
    id: root

    property int temp: 0
    property string sensorPath: ""

    Component.onCompleted: {
        detectSensorProc.running = true;
    }

    Process {
        id: detectSensorProc

        running: false
        command: ["sh", "-c",
            'for z in /sys/class/thermal/thermal_zone*; do ' +
            '  [ -f "$z/type" ] && [ -f "$z/temp" ] || continue; ' +
            '  t=$(cat "$z/type" 2>/dev/null); ' +
            '  case "$t" in x86_pkg_temp|k10temp|coretemp|cpu-thermal|cpu_thermal|soc_thermal) echo "$z/temp"; exit 0 ;; esac; ' +
            'done; ' +
            'for h in /sys/class/hwmon/hwmon*; do ' +
            '  [ -f "$h/name" ] && [ -f "$h/temp1_input" ] || continue; ' +
            '  n=$(cat "$h/name" 2>/dev/null); ' +
            '  case "$n" in coretemp|k10temp|zenpower|cpu_thermal|fam15h_power) echo "$h/temp1_input"; exit 0 ;; esac; ' +
            'done; ' +
            'if [ -f /sys/class/thermal/thermal_zone0/temp ]; then echo /sys/class/thermal/thermal_zone0/temp; exit 0; fi; ' +
            'for f in /sys/class/hwmon/hwmon*/temp1_input; do [ -f "$f" ] && echo "$f" && exit 0; done']

        stdout: StdioCollector {
            onStreamFinished: {
                const found = String(this.text || "").trim();
                Qt.callLater(() => {
                    root.sensorPath = found;
                    if (found.length > 0)
                        thermalZone.reload();
                });
            }
        }
    }

    FileView {
        id: thermalZone

        path: root.sensorPath
        onLoaded: {
            let raw = parseInt(thermalZone.text().trim(), 10);
            if (!isNaN(raw) && raw > 0)
                root.temp = raw > 1000 ? Math.round(raw / 1000) : raw;
        }
        onLoadFailed: () => {
        }
    }

    Process {
        id: tempProc

        command: ["sh", "-c", "for f in /sys/class/hwmon/hwmon*/temp1_input /sys/class/hwmon/hwmon*/temp2_input; do if [ -f \"$f\" ]; then cat \"$f\" && exit; fi; done 2>/dev/null || sensors 2>/dev/null | grep -i 'Package id 0:\\|Tctl:' | awk '{print $3}' | tr -d '+°C' | head -n1"]

        stdout: StdioCollector {
            onStreamFinished: {
                let textVal = text.trim();
                if (textVal) {
                    let val = parseFloat(textVal);
                    if (!isNaN(val)) {
                        if (val > 1000)
                            val = val / 1000;

                        root.temp = Math.round(val);
                    }
                }
            }
        }

    }

    Timer {
        interval: 3000
        running: !Idle.monitorsOff && (typeof IPCLoader !== "undefined" && IPCLoader ? !IPCLoader.isLockscreenOpen : true)
        repeat: true
        triggeredOnStart: true
        onTriggered: {
            if (root.sensorPath !== "") {
                thermalZone.reload();
                let raw = parseInt(thermalZone.text().trim(), 10);
                if (!isNaN(raw) && raw > 0) {
                    root.temp = raw > 1000 ? Math.round(raw / 1000) : raw;
                    return ;
                }
            }
            if (!tempProc.running)
                tempProc.running = true;
        }
    }

}
