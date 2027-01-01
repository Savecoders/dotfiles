// Config.qml — Central configuration singleton
// RULE: Outside of this file, do NOT write chained manual guards like `Config.settings && Config.settings.x && Config.settings.x.y`.
// Use `Config.get("x.y", fallback)` for safe path resolution with fallbacks, or `Config.settings` for reactive property bindings.

import QtCore
import QtQuick
import Quickshell
import Quickshell.Io
import qs.core
import qs.services
pragma Singleton

Singleton {
    id: root

    property string filePath: Directories.shellConfigPath
    property alias settings: jsonAdapterConfig
    property bool initialized: false
    property var _pendingUpdates: []
    property int readWriteDelay: 50
    property bool blockWrites: false
    property bool pauseAutoSave: false
    readonly property string barPosition: ((root.settings && root.settings.bar && root.settings.bar.position) ? root.settings.bar.position : "bottom").toLowerCase()

    function get(path, fallback) {
        let obj = root.settings;
        if (!obj || typeof path !== "string")
            return fallback;

        let keys = path.split(".");
        for (let i = 0; i < keys.length; ++i) {
            let k = keys[i];
            if (obj === null || obj === undefined || typeof obj !== "object" || obj[k] === undefined)
                return fallback;

            obj = obj[k];
        }
        return (obj !== undefined && obj !== null) ? obj : fallback;
    }

    function _applyKey(nestedKey, value) {
        let keys = nestedKey.split(".");
        let obj = root.settings;
        if (!obj)
            return false;

        for (let i = 0; i < keys.length - 1; ++i) {
            let k = keys[i];
            if (obj[k] === undefined || obj[k] === null || typeof obj[k] !== "object")
                obj[k] = {
            };

            obj = obj[k];
            if (!obj)
                return false;

        }
        let convertedValue = value;
        if (typeof value === "string") {
            let trimmed = value.trim();
            if (trimmed === "true" || trimmed === "false" || (!isNaN(Number(trimmed)) && trimmed !== "")) {
                try {
                    convertedValue = JSON.parse(trimmed);
                } catch (e) {
                    convertedValue = value;
                }
            }
        }
        obj[keys[keys.length - 1]] = convertedValue;
        return true;
    }

    function updateKey(nestedKey, value) {
        if (!root.initialized) {
            let queued = root._pendingUpdates.slice();
            queued.push({ key: nestedKey, value: value });
            root._pendingUpdates = queued;
            return ;
        }
        if (root._applyKey(nestedKey, value))
            configFileView.adapterUpdated();
    }

    function _flushPendingUpdates() {
        if (!root._pendingUpdates.length)
            return ;

        const pending = root._pendingUpdates.slice();
        root._pendingUpdates = [];
        let changed = false;
        for (let i = 0; i < pending.length; ++i) {
            if (root._applyKey(pending[i].key, pending[i].value))
                changed = true;
        }
        if (changed)
            configFileView.adapterUpdated();
    }

    onPauseAutoSaveChanged: {
        root.blockWrites = root.pauseAutoSave;
        if (!root.pauseAutoSave)
            configFileView.adapterUpdated();

    }

    Timer {
        id: fileReloadTimer

        interval: root.readWriteDelay
        repeat: false
        onTriggered: configFileView.reload()
    }

    Timer {
        id: fileWriteTimer

        interval: root.readWriteDelay
        repeat: false
        onTriggered: {
            if (!root.initialized || root.blockWrites)
                return ;

            configFileView.writeAdapter();
        }
    }

    FileView {
        id: configFileView

        path: root.filePath
        watchChanges: true
        blockWrites: root.blockWrites
        onFileChanged: fileReloadTimer.restart()
        onAdapterUpdated: {
            if (root.initialized)
                fileWriteTimer.restart();
        }
        onLoaded: {
            root.initialized = true;
            root._flushPendingUpdates();
        }
        onLoadFailed: (error) => {
            root.initialized = true;
            root._flushPendingUpdates();
            if (error == FileViewError.FileNotFound)
                configFileView.writeAdapter();

        }

        JsonAdapter {
            id: jsonAdapterConfig

            property var plugins: ({
            })
            property var monitors: ({
            })
            property int minutesBetweenHealthNotif: 30
            property string font: "SF Pro Display"
            property string iconFont: "Material Symbols Rounded"
            property int borderRadius: 20
            property int animationSpeed: 200
            property bool usePfpInsteadOfLogo: false
            property string pfpLocation: "~/.face"
            property string nightmodeColourTemp: "5500"
            property bool nightmodeOnStartup: false
            property string weatherLocation: ""
            property JsonObject bar
            property JsonObject desktop
            property string currentWallpaper: Quickshell.shellDir + "/assets/default_blank.png"
            property string previousWallpaper: "null"
            property string secondPreviousWallpaper: "null"
            property string wallpaperToSet: Quickshell.shellDir + "/assets/default_blank.png"
            property JsonObject colours
            property JsonObject componentControl
            property JsonObject recorder
            property JsonObject notifications
            property JsonObject overlays
            property JsonObject idle
            property JsonObject lockscreen
            property JsonObject misc
            property JsonObject shell
            property JsonObject theme
            property JsonObject hyprland
            property JsonObject keyboard

            onWeatherLocationChanged: {
                Weather.reload();
            }

            bar: JsonObject {
                property bool floating: true
                property bool smoothEdgesShown: false
                property bool workspacesCenterAligned: true
                property bool orientBatteryIcon: true
                property bool expand: false
                property string position: "left"
                property int margin: 10
                property var leftWidgets: ["icon", "workspaces"]
                property var rightWidgets: ["systray", "cpu", "ram", "temp", "battery", "keyboard", "notifications", "quickactions", "recording", "time"]
            }

            desktop: JsonObject {
                property bool desktopRoundingShown: true
                property bool dimDesktopWallpaper: false
                property string targetScreen: "all"
                property int desktopGap: 4
                property int gapsIn: 4
                property int gapsOut: 16
                property int workspaceGaps: 0
            }

            colours: JsonObject {
                property bool enableScheme: true
                property string genType: "scheme-expressive"
                property string mode: "dark"
                property bool useCustom: false
                property int sourceColorIndex: 0

                onEnableSchemeChanged: {
                    if (root.initialized)
                        Wallpaper.changeColourProp();
                }
                onGenTypeChanged: {
                    if (root.initialized)
                        Wallpaper.changeColourProp();
                }
                onSourceColorIndexChanged: {
                    if (root.initialized)
                        Wallpaper.changeColourProp();
                }
                onModeChanged: {
                    if (root.initialized)
                        Wallpaper.changeColourProp();
                }
                onUseCustomChanged: {
                    if (root.initialized && useCustom == false)
                        Wallpaper.changeColourProp();

                }
            }

            componentControl: JsonObject {
                property bool barIsEnabled: true
                property bool notifsIsEnabled: true
                property bool dashboardIsEnabled: true
                property bool lockscreenIsEnabled: true
                property bool desktopIsEnabled: true
            }

            recorder: JsonObject {
                property string screen: ""
                property string encoder: "libx264"
                property string output_loc: "~/Videos"
                property int fps: 60
                property bool recordSystemAudio: true
                property bool recordMicrophone: false
            }

            notifications: JsonObject {
                property bool enabled: true
                property bool doNotDisturb: false
                property int timeout: 6000
                property string position: "top-right"
                property bool compactMode: false
                property bool showTimeoutBar: true
                property bool privacyMode: false
                property int maxVisiblePopups: 5
                property bool soundEnabled: true
            }

            overlays: JsonObject {
                property bool enabled: true
            }

            idle: JsonObject {
                property bool enabled: true
                property bool keepAwake: false
                property bool lockBeforeSuspend: true
                property bool fadeDimEnabled: true
                property JsonObject ac
                property JsonObject battery

                ac: JsonObject {
                    property int dimTimeout: 120
                    property int lockTimeout: 300
                    property int dpmsTimeout: 360
                    property int suspendTimeout: 1800
                }

                battery: JsonObject {
                    property int dimTimeout: 60
                    property int lockTimeout: 180
                    property int dpmsTimeout: 240
                    property int suspendTimeout: 600
                }

            }

            lockscreen: JsonObject {
                property bool blurBackground: true
                property bool showClock: true
                property bool showDate: true
                property bool showMedia: true
                property bool showSystemPill: true
                property bool showPowerBtn: true
            }

            misc: JsonObject {
                property string githubUsername: ""
                property int audioIncrement: 5
                property bool settingsSidebarCollapsed: false
            }

            shell: JsonObject {
                property string version: "1.0.0"
            }

            theme: JsonObject {
                property JsonObject transparency

                transparency: JsonObject {
                    property bool enabled: false
                    property real opacity: 0.85
                    property bool blur: true
                }

            }

            hyprland: JsonObject {
                property JsonObject transparency
                property JsonObject blur

                transparency: JsonObject {
                    property bool enabled: false
                    property real activeOpacity: 0.95
                    property real inactiveOpacity: 0.85
                }

                blur: JsonObject {
                    property bool enabled: true
                    property int size: 4
                }

            }

            keyboard: JsonObject {
                property var layouts: []
                property var variants: []
                property string model: ""
                property string switchOption: ""
                property string widgetStyle: "icon"
            }

        }

    }

}
