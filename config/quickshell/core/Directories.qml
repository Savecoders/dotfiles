import QtQuick
import Quickshell
pragma Singleton

Singleton {
    id: root

    readonly property string stateDir: {
        const xdgState = Quickshell.env("XDG_STATE_HOME") || "";
        const base = xdgState.length > 0 ? xdgState : ((Quickshell.env("HOME") || "") + "/.local/state");
        return base + "/savior";
    }
    readonly property string cacheDir: {
        const xdgCache = Quickshell.env("XDG_CACHE_HOME") || "";
        const base = xdgCache.length > 0 ? xdgCache : ((Quickshell.env("HOME") || "") + "/.cache");
        return base + "/savior";
    }
    property string audioStatePath: stateDir + "/audio-state.json"
    property string notificationsPath: cacheDir + "/notifications.json"
    property string coverArt: cacheDir + "/coverArt"
    property string shellConfigPath: Quickshell.shellDir + "/settings/settings.json"
    property string scriptsPath: Quickshell.shellDir + "/scripts"
    property string defaultsPath: Quickshell.shellDir + "/assets"

    Component.onCompleted: {
        Quickshell.execDetached(["mkdir", "-p", root.stateDir, root.cacheDir]);
    }
}
