import QtQuick
import Quickshell
import Quickshell.Io
import qs.core
import qs.services
pragma Singleton

Singleton {
    id: root

    readonly property var weatherIcons: ({
        "113": "wb_sunny",
        "116": "partly_cloudy_day",
        "119": "cloud",
        "122": "cloudy",
        "143": "foggy",
        "176": "rainy",
        "179": "weather_snowy",
        "182": "weather_snowy",
        "185": "weather_snowy",
        "200": "thunderstorm",
        "227": "weather_snowy",
        "230": "severe_cold",
        "248": "foggy",
        "260": "foggy",
        "263": "rainy",
        "266": "rainy",
        "281": "weather_snowy",
        "284": "weather_snowy",
        "293": "rainy",
        "296": "rainy",
        "299": "rainy",
        "302": "rainy",
        "305": "rainy_heavy",
        "308": "rainy_heavy",
        "311": "weather_snowy",
        "314": "weather_snowy",
        "317": "weather_snowy",
        "320": "weather_snowy",
        "323": "weather_snowy",
        "326": "weather_snowy",
        "329": "weather_snowy",
        "332": "weather_snowy",
        "335": "weather_snowy",
        "338": "weather_snowy",
        "350": "weather_snowy",
        "353": "rainy",
        "356": "rainy_heavy",
        "359": "rainy_heavy",
        "362": "weather_snowy",
        "365": "weather_snowy",
        "368": "weather_snowy",
        "371": "weather_snowy",
        "374": "weather_snowy",
        "377": "weather_snowy",
        "386": "thunderstorm",
        "389": "thunderstorm",
        "392": "thunderstorm",
        "395": "thunderstorm"
    })
    property string location: ""
    property string icon: "partly_cloudy_day"
    property string desc: "Loading..."
    property string temp: "--"
    property real tempNum: 0
    property string feelsLike: "--"
    property string humidity: "--"
    property string windSpeed: "--"
    property bool isLoading: false
    property bool hasError: false

    function getWeatherIcon(code: string) : string {
        if (code && weatherIcons.hasOwnProperty(code))
            return weatherIcons[code];

        return "partly_cloudy_day";
    }

    function fetchWeather() {
        const query = (location && location !== "REPLACE" && location.trim() !== "") ? encodeURIComponent(location.trim()) : "";
        const url = query ? `https://wttr.in/${query}?format=j1` : "https://wttr.in/?format=j1";
        root.isLoading = true;
        root.hasError = false;
        Requests.get(url, (text) => {
            root.isLoading = false;
            try {
                const data = JSON.parse(text);
                if (!data || !data.current_condition || !data.current_condition[0]) {
                    root.hasError = true;
                    return ;
                }
                const json = data.current_condition[0];
                if (!query && data.nearest_area && data.nearest_area[0] && data.nearest_area[0].areaName && data.nearest_area[0].areaName[0]) {
                    const detected = String(data.nearest_area[0].areaName[0].value || "").trim();
                    if (detected.length > 0 && root.location === "")
                        root.location = detected;
                }
                root.icon = root.getWeatherIcon(String(json.weatherCode));
                root.desc = (json.weatherDesc && json.weatherDesc[0]) ? json.weatherDesc[0].value.trim() : "";
                root.tempNum = parseFloat(json.temp_C) || 0;
                root.temp = `${Math.round(root.tempNum)}°C`;
                root.feelsLike = json.FeelsLikeC ? `${Math.round(parseFloat(json.FeelsLikeC))}°C` : "--";
                root.humidity = json.humidity ? `${json.humidity}%` : "--";
                root.windSpeed = json.windspeedKmph ? `${json.windspeedKmph} km/h` : "--";
                root.hasError = false;
            } catch (e) {
                console.warn("[Weather] Failed to parse response:", e);
                root.hasError = true;
            }
        });
    }

    function reload() {
        if (!Config.initialized)
            return ;

        let configured = (Config.settings && Config.settings.weatherLocation) ? String(Config.settings.weatherLocation).trim() : "";
        if (configured !== "REPLACE")
            location = configured;

        fetchWeather();
    }

    Component.onCompleted: {
        if (Config.initialized)
            reload();
    }

    Connections {
        target: Config
        function onInitializedChanged() {
            if (Config.initialized)
                root.reload();
        }
    }

    Connections {
        function onWeatherLocationChanged() {
            root.reload();
        }

        target: Config.settings
    }

    Timer {
        interval: 300000 // 5 minutes
        running: true
        repeat: true
        onTriggered: root.fetchWeather()
    }

}
