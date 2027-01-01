import QtQuick
pragma Singleton

QtObject {
    readonly property var definitions: [{
        "widgetId": "systray",
        "displayName": "System Tray",
        "iconCode": "apps",
        "previewIcon": "apps",
        "previewText": "Tray",
        "previewWidth": 70
    }, {
        "widgetId": "recording",
        "displayName": "Recording",
        "iconCode": "screen_record",
        "previewIcon": "screen_record",
        "previewText": "REC",
        "previewWidth": 68
    }, {
        "widgetId": "notifications",
        "displayName": "Notifications",
        "iconCode": "notifications",
        "previewIcon": "notifications",
        "previewText": "3",
        "previewWidth": 54
    }, {
        "widgetId": "quickactions",
        "displayName": "Quick Status & Actions",
        "iconCode": "dashboard",
        "previewIcon": "tune",
        "previewIcons": ["tune", "wifi"],
        "previewText": "Status",
        "previewWidth": 72
    }, {
        "widgetId": "battery",
        "displayName": "Battery",
        "iconCode": "battery_android_bolt",
        "previewIcon": "battery_android_bolt",
        "previewText": "100%",
        "previewWidth": 68
    }, {
        "widgetId": "cpu",
        "displayName": "CPU",
        "iconCode": "memory",
        "previewIcon": "memory",
        "previewText": "38%",
        "previewWidth": 64
    }, {
        "widgetId": "ram",
        "displayName": "RAM",
        "iconCode": "storage",
        "previewIcon": "storage",
        "previewText": "61%",
        "previewWidth": 64
    }, {
        "widgetId": "temp",
        "displayName": "Temperature",
        "iconCode": "thermostat",
        "previewIcon": "thermostat",
        "previewText": "52°C",
        "previewWidth": 70
    }, {
        "widgetId": "weather",
        "displayName": "Weather",
        "iconCode": "partly_cloudy_day",
        "previewIcon": "partly_cloudy_day",
        "previewText": "24°C",
        "previewWidth": 68
    }, {
        "widgetId": "media",
        "displayName": "Media Player",
        "iconCode": "music_note",
        "previewIcon": "music_note",
        "previewText": "Play",
        "previewWidth": 76
    }, {
        "widgetId": "keyboard",
        "displayName": "Keyboard Layout",
        "iconCode": "keyboard",
        "previewIcon": "keyboard",
        "previewText": "EN",
        "previewWidth": 58
    }, {
        "widgetId": "time",
        "displayName": "Clock & Calendar",
        "iconCode": "schedule",
        "previewIcon": "schedule",
        "previewText": "12:34",
        "previewWidth": 72
    }]

    function definitionForId(widgetId) {
        if (!widgetId)
            return null;

        const normalized = String(widgetId).toLowerCase();
        for (let i = 0; i < definitions.length; i++) {
            if (definitions[i].widgetId === normalized)
                return definitions[i];

        }
        return null;
    }

    function displayName(widgetId) {
        const def = definitionForId(widgetId);
        return def ? def.displayName : widgetId;
    }

    function previewWidth(widgetId) {
        const def = definitionForId(widgetId);
        return def ? def.previewWidth : 60;
    }

}
