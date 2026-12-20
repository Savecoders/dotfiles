import QtQuick
import Quickshell
import Quickshell.Io
pragma Singleton

Singleton {
    id: root

    property bool available: false
    property int brightnessPercent: 50
    property int maxBrightness: 100
    property int lastRaw: -1

    function getBrightnessPercent(p) {
        if (maxBrightness > 0) {
            const pct = Math.max(0, Math.min(100, Math.round((p / maxBrightness) * 100)));
            if (pct !== brightnessPercent)
                brightnessPercent = pct;

        }
    }

    function setBrightnessPercent(p) {
        if (!root.available)
            return ;

        const clamped = Math.max(0, Math.min(100, Math.round(p)));
        brightnessPercent = clamped;
        Quickshell.execDetached(["brightnessctl", "-c", "backlight", "s", `${clamped}%`]);
    }

    function update() {
        if (root.available && brightnessFile.path !== "") {
            brightnessFile.reload();
            const raw = parseInt(brightnessFile.text().trim(), 10);
            if (!isNaN(raw))
                getBrightnessPercent(raw);

        }
    }

    Process {
        id: initProc

        running: true
        command: ["sh", "-c", "command -v brightnessctl >/dev/null 2>&1 && brightnessctl -m -c backlight info 2>/dev/null || true"]

        stdout: SplitParser {
            onRead: (data) => {
                if (!data)
                    return ;

                const parts = data.trim().split(",");
                if (parts.length >= 5 && parts[1] === "backlight") {
                    const devName = parts[0];
                    const currRaw = parseInt(parts[2], 10);
                    const maxRaw = parseInt(parts[4], 10);
                    if (!isNaN(maxRaw) && maxRaw > 0)
                        root.maxBrightness = maxRaw;

                    if (devName) {
                        brightnessFile.path = "/sys/class/backlight/" + devName + "/brightness";
                        root.available = true;
                    }
                    if (!isNaN(currRaw))
                        root.getBrightnessPercent(currRaw);

                }
            }
        }

    }

    FileView {
        id: brightnessFile

        path: ""
        onLoadFailed: () => {
        }
    }

    Timer {
        id: pollTimer

        interval: 150
        running: root.available && brightnessFile.path !== ""
        repeat: true
        onTriggered: {
            if (brightnessFile.path !== "") {
                brightnessFile.reload();
                const raw = parseInt(brightnessFile.text().trim(), 10);
                if (!isNaN(raw) && raw !== root.lastRaw) {
                    root.lastRaw = raw;
                    root.getBrightnessPercent(raw);
                }
            }
        }
    }

}
