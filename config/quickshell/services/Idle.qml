import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import Quickshell.Wayland
import qs.core
import qs.features
import qs.services
pragma Singleton

Singleton {
    id: root

    // Configuration properties
    readonly property bool enabled: (Config.settings && Config.settings.idle && Config.settings.idle.enabled !== undefined) ? Config.settings.idle.enabled : true
    readonly property bool keepAwake: !!(Config.settings && Config.settings.idle && Config.settings.idle.keepAwake)
    readonly property bool lockBeforeSuspend: (Config.settings && Config.settings.idle && Config.settings.idle.lockBeforeSuspend !== undefined) ? Config.settings.idle.lockBeforeSuspend : true
    readonly property bool fadeDimEnabled: (Config.settings && Config.settings.idle && Config.settings.idle.fadeDimEnabled !== undefined) ? Config.settings.idle.fadeDimEnabled : true
    // AC vs Battery detection
    readonly property bool isBatteryMode: !Power.charging && Power.status === "Discharging"
    // Timeouts in seconds
    readonly property var _activeTimeouts: (Config.settings && Config.settings.idle) ? (isBatteryMode ? Config.settings.idle.battery : Config.settings.idle.ac) : null
    readonly property int dimTimeout: (_activeTimeouts && _activeTimeouts.dimTimeout !== undefined) ? _activeTimeouts.dimTimeout : (isBatteryMode ? 120 : 300)
    readonly property int lockTimeout: (_activeTimeouts && _activeTimeouts.lockTimeout !== undefined) ? _activeTimeouts.lockTimeout : (isBatteryMode ? 300 : 600)
    readonly property int dpmsTimeout: (_activeTimeouts && _activeTimeouts.dpmsTimeout !== undefined) ? _activeTimeouts.dpmsTimeout : (isBatteryMode ? 360 : 900)
    readonly property int suspendTimeout: (_activeTimeouts && _activeTimeouts.suspendTimeout !== undefined) ? _activeTimeouts.suspendTimeout : (isBatteryMode ? 600 : 1800)
    // State tracking
    property bool isDimmed: false
    property int savedBrightness: 50
    property bool monitorsOff: false
    // External inhibition (e.g. keepAwake mode)
    readonly property bool isInhibited: keepAwake || !enabled

    function toggleKeepAwake() {
        setKeepAwake(!keepAwake);
    }

    function setKeepAwake(val) {
        Config.updateKey("idle.keepAwake", !!val);
    }

    function lock() {
        IPCLoader.isLockscreenOpen = true;
    }

    function suspend() {
        if (lockBeforeSuspend)
            lock();

        Quickshell.execDetached(["systemctl", "suspend"]);
    }

    function dimDisplay() {
        if (!fadeDimEnabled || isDimmed)
            return ;

        savedBrightness = Brightness.brightnessPercent;
        isDimmed = true;
        Brightness.setBrightnessPercent(Math.min(15, Brightness.brightnessPercent));
    }

    function restoreDisplay() {
        if (!isDimmed)
            return ;

        Brightness.setBrightnessPercent(savedBrightness > 0 ? savedBrightness : 50);
        isDimmed = false;
    }

    function turnOffDisplays() {
        if (monitorsOff)
            return ;

        monitorsOff = true;
        Hyprland.dispatch("dpms off");
    }

    function turnOnDisplays() {
        if (!monitorsOff)
            return ;

        monitorsOff = false;
        Hyprland.dispatch("dpms on");
    }

    function _rearm() {
        dimMonitor.enabled = false;
        lockMonitor.enabled = false;
        dpmsMonitor.enabled = false;
        suspendMonitor.enabled = false;
        Qt.callLater(_applyMonitors);
    }

    function _applyMonitors() {
        const canRun = enabled && !isInhibited;
        dimMonitor.enabled = canRun && dimTimeout > 0;
        lockMonitor.enabled = canRun && lockTimeout > 0;
        dpmsMonitor.enabled = canRun && dpmsTimeout > 0;
        suspendMonitor.enabled = canRun && suspendTimeout > 0;
    }

    onDimTimeoutChanged: _rearm()
    onLockTimeoutChanged: _rearm()
    onDpmsTimeoutChanged: _rearm()
    onSuspendTimeoutChanged: _rearm()
    onIsInhibitedChanged: _rearm()
    Component.onCompleted: {
        Qt.callLater(_applyMonitors);
    }

    // 1. Dim Monitor
    IdleMonitor {
        id: dimMonitor

        timeout: Math.max(1, root.dimTimeout)
        respectInhibitors: true
        enabled: false
        onIsIdleChanged: {
            if (!enabled)
                return ;

            if (isIdle)
                root.dimDisplay();
            else
                root.restoreDisplay();
        }
    }

    // 2. Lock Monitor
    IdleMonitor {
        id: lockMonitor

        timeout: Math.max(1, root.lockTimeout)
        respectInhibitors: true
        enabled: false
        onIsIdleChanged: {
            if (!enabled)
                return ;

            if (isIdle)
                root.lock();

        }
    }

    // 3. DPMS Monitor
    IdleMonitor {
        id: dpmsMonitor

        timeout: Math.max(1, root.dpmsTimeout)
        respectInhibitors: true
        enabled: false
        onIsIdleChanged: {
            if (!enabled)
                return ;

            if (isIdle) {
                root.turnOffDisplays();
            } else {
                root.turnOnDisplays();
                root.restoreDisplay();
            }
        }
    }

    // 4. Suspend Monitor
    IdleMonitor {
        id: suspendMonitor

        timeout: Math.max(1, root.suspendTimeout)
        respectInhibitors: true
        enabled: false
        onIsIdleChanged: {
            if (!enabled)
                return ;

            if (isIdle)
                root.suspend();

        }
    }

    // 5. Systemd Inhibitor (Process)
    Process {
        id: systemdInhibitor

        running: root.enabled && root.keepAwake
        command: ["systemd-inhibit", "--what=idle:sleep", "--who=Quickshell", "--why=Keep awake mode active", "--mode=block", "sleep", "infinity"]
    }

    // 6. DBus Sleep Watcher (PrepareForSleep)
    Process {
        id: sleepWatcher

        running: true
        command: ["dbus-monitor", "--system", "type='signal',sender='org.freedesktop.login1',member='PrepareForSleep'"]
        onExited: () => {
            sleepWatcher.running = true;
        }

        stdout: SplitParser {
            onRead: (line) => {
                if (line.indexOf("boolean true") >= 0) {
                    if (root.enabled && root.lockBeforeSuspend)
                        root.lock();

                } else if (line.indexOf("boolean false") >= 0) {
                    root.turnOnDisplays();
                    root.restoreDisplay();
                    Time.resync();
                }
            }
        }

    }

}
