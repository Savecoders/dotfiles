import QtQuick
import Quickshell
import Quickshell.Io
import qs.core
pragma Singleton

Singleton {
    id: root

    property bool isNightmodeOn: false
    readonly property int targetTemp: {
        let raw = (Config.settings && Config.settings.nightmodeColourTemp !== undefined) ? Config.settings.nightmodeColourTemp : "4500";
        let parsed = parseInt(raw, 10);
        if (isNaN(parsed))
            parsed = 4500;
        return Math.max(1000, Math.min(10000, parsed));
    }
    property bool _requestedOn: false
    property var _queuedRequest: null

    function _dispatch(enable, temp) {
        if (applyProc.running) {
            root._queuedRequest = { on: enable, temp: temp };
            return ;
        }
        root._requestedOn = enable;
        if (enable) {
            applyProc.command = ["sh", "-c",
                'temp="$1"; ' +
                'if command -v hyprsunset >/dev/null 2>&1 && command -v hyprctl >/dev/null 2>&1 && [ -n "$HYPRLAND_INSTANCE_SIGNATURE" ]; then ' +
                '  if hyprctl hyprsunset temperature "$temp" >/dev/null 2>&1; then exit 0; fi; ' +
                '  if command -v systemctl >/dev/null 2>&1 && systemctl --user cat hyprsunset.service >/dev/null 2>&1; then ' +
                '    systemctl --user start hyprsunset.service >/dev/null 2>&1 || true; ' +
                '  fi; ' +
                '  if ! pgrep -x hyprsunset >/dev/null 2>&1; then ' +
                '    nohup hyprsunset --identity >/dev/null 2>&1 </dev/null & ' +
                '  fi; ' +
                '  i=0; while [ "$i" -lt 30 ]; do ' +
                '    if hyprctl hyprsunset temperature "$temp" >/dev/null 2>&1; then exit 0; fi; ' +
                '    sleep 0.1; i=$((i + 1)); ' +
                '  done; ' +
                '  exit 1; ' +
                'elif command -v gammastep >/dev/null 2>&1; then ' +
                '  pkill -x gammastep >/dev/null 2>&1 || true; ' +
                '  nohup gammastep -O "$temp" >/dev/null 2>&1 </dev/null & ' +
                '  exit 0; ' +
                'elif command -v hyprshade >/dev/null 2>&1; then ' +
                '  hyprshade on blue-light-filter >/dev/null 2>&1; exit $?; ' +
                'fi; exit 1',
                "nightmode-on", String(temp)];
        } else {
            applyProc.command = ["sh", "-c",
                'if command -v hyprctl >/dev/null 2>&1 && [ -n "$HYPRLAND_INSTANCE_SIGNATURE" ]; then ' +
                '  hyprctl hyprsunset identity >/dev/null 2>&1 || true; ' +
                'fi; ' +
                'if command -v gammastep >/dev/null 2>&1; then ' +
                '  pkill -x gammastep >/dev/null 2>&1 || true; ' +
                'fi; ' +
                'if command -v hyprshade >/dev/null 2>&1; then ' +
                '  hyprshade off >/dev/null 2>&1 || true; ' +
                'fi; exit 0'];
        }
        applyProc.running = true;
    }

    function turnOn(persist) {
        if (persist === true)
            Config.updateKey("nightmodeOnStartup", true);
        root._dispatch(true, root.targetTemp);
    }

    function turnOff(persist) {
        if (persist === true)
            Config.updateKey("nightmodeOnStartup", false);
        root._dispatch(false, root.targetTemp);
    }

    function toggle() {
        if (root.isNightmodeOn)
            root.turnOff(true);
        else
            root.turnOn(true);
    }

    function checkState() {
        if (!checkProc.running)
            checkProc.running = true;
    }

    onTargetTempChanged: {
        if (root.isNightmodeOn && Config.initialized)
            root._dispatch(true, root.targetTemp);
    }

    Process {
        id: applyProc

        running: false
        onExited: (exitCode) => {
            const requested = root._requestedOn;
            const code = exitCode;
            Qt.callLater(() => {
                if (code === 0)
                    root.isNightmodeOn = requested;
                else if (requested)
                    root.isNightmodeOn = false;

                if (root._queuedRequest !== null) {
                    const next = root._queuedRequest;
                    root._queuedRequest = null;
                    root._dispatch(next.on, next.temp);
                }
            });
        }
    }

    Process {
        id: checkProc

        running: false
        command: ["sh", "-c",
            'if command -v hyprctl >/dev/null 2>&1 && [ -n "$HYPRLAND_INSTANCE_SIGNATURE" ]; then ' +
            '  out=$(hyprctl hyprsunset temperature 2>/dev/null || true); ' +
            '  case "$out" in ' +
            '    ""|*identity*|*6000*) ;; ' +
            '    *[0-9]*) echo on; exit 0 ;; ' +
            '  esac; ' +
            'fi; ' +
            'if pgrep -x gammastep >/dev/null 2>&1 || (command -v hyprshade >/dev/null 2>&1 && hyprshade current 2>/dev/null | grep -q blue-light-filter); then ' +
            '  echo on; ' +
            'else echo off; fi']

        stdout: SplitParser {
            onRead: (data) => {
                let res = String(data).trim() === "on";
                Qt.callLater(() => {
                    root.isNightmodeOn = res;
                });
            }
        }
    }
}
