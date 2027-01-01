import QtQuick
import Quickshell
import Quickshell.Hyprland as QH
import Quickshell.Io
import qs.core
import qs.services
pragma Singleton

Singleton {
    id: root

    readonly property bool isHyprland: Compositor.require("hyprland")

    // Live keyboard state from Hyprland
    property var liveLayouts: []
    property var liveVariants: []
    property string liveModel: ""
    property string liveOptions: ""
    property int activeIndex: 0
    property string activeLayout: ""
    property string activeVariant: ""
    property string activeKeymap: ""
    property bool capsLock: false
    property string activeCode: "?"

    // XKB catalog loaded dynamically from system base.lst / localectl
    property var availableLayouts: []
    property var variantsByLayout: ({})
    property var _validSymbols: ({})
    property bool catalogLoaded: false

    // Configured settings (reactive to Config.settings.keyboard; falls back to live Hyprland state)
    readonly property bool _hasSavedLayouts: !!(Config.settings && Config.settings.keyboard && Array.isArray(Config.settings.keyboard.layouts) && Config.settings.keyboard.layouts.length > 0)
    readonly property var configuredLayouts: root._hasSavedLayouts ? Config.settings.keyboard.layouts : root.liveLayouts
    readonly property var configuredVariants: {
        const cfg = (Config.settings && Config.settings.keyboard && Array.isArray(Config.settings.keyboard.variants))
            ? Config.settings.keyboard.variants
            : [];
        const base = root._hasSavedLayouts ? cfg : root.liveVariants;
        const result = [];
        for (let i = 0; i < root.configuredLayouts.length; i++)
            result.push(base[i] ? String(base[i]) : "");
        return result;
    }
    readonly property string configuredModel: root._hasSavedLayouts
        ? String(Config.settings.keyboard.model || "")
        : root.liveModel
    readonly property string configuredSwitchOption: root._hasSavedLayouts
        ? String(Config.settings.keyboard.switchOption || "")
        : root._extractSwitchOption(root.liveOptions)
    readonly property string widgetStyle: {
        const s = (Config.settings && Config.settings.keyboard && Config.settings.keyboard.widgetStyle)
            ? String(Config.settings.keyboard.widgetStyle)
            : "icon";
        return (s === "icon" || s === "inline" || s === "minimal") ? s : "icon";
    }

    readonly property var modelPresets: [
        { code: "", name: "Default (Auto)" },
        { code: "pc105", name: "Generic 105-key PC (ISO)" },
        { code: "pc104", name: "Generic 104-key PC (ANSI)" },
        { code: "apple", name: "Apple Keyboard" },
        { code: "macbook79", name: "MacBook / MacBook Pro" },
        { code: "thinkpad", name: "ThinkPad" },
        { code: "chromebook", name: "Chromebook" }
    ]

    readonly property var switchOptionPresets: [
        { code: "", name: "None" },
        { code: "grp:alt_shift_toggle", name: "Alt + Shift" },
        { code: "grp:win_space_toggle", name: "Super + Space" },
        { code: "grp:ctrl_shift_toggle", name: "Ctrl + Shift" },
        { code: "grp:ctrl_alt_toggle", name: "Ctrl + Alt" },
        { code: "grp:caps_toggle", name: "Caps Lock" },
        { code: "grp:shifts_toggle", name: "Both Shift Keys" },
        { code: "grp:alt_space_toggle", name: "Alt + Space" }
    ]

    readonly property var widgetStylePresets: [
        { code: "icon", name: "Icon Above Code" },
        { code: "inline", name: "Inline Icon + Code" },
        { code: "minimal", name: "Minimal Text" }
    ]

    readonly property var _isoMap: ({
        "us": "EN", "gb": "EN", "au": "EN", "za": "EN", "ie": "EN", "ca": "EN",
        "es": "ES", "latam": "ES",
        "pt": "PT", "br": "PT",
        "fr": "FR", "be": "FR",
        "de": "DE", "at": "DE", "ch": "DE",
        "it": "IT", "nl": "NL", "pl": "PL", "ru": "RU", "ua": "UK",
        "jp": "JA", "kr": "KO", "cn": "ZH", "tw": "ZH",
        "ara": "AR", "il": "HE", "gr": "EL", "tr": "TR",
        "se": "SV", "no": "NO", "dk": "DA", "fi": "FI",
        "cz": "CS", "sk": "SK", "hu": "HU", "ro": "RO", "bg": "BG",
        "hr": "HR", "rs": "SR", "si": "SL", "lt": "LT", "lv": "LV", "ee": "ET",
        "in": "HI", "th": "TH", "vn": "VI", "id": "ID", "ph": "TL",
        "is": "IS", "ir": "FA", "ge": "KA", "am": "HY"
    })

    readonly property var _fallbackLayouts: [
        { code: "us", name: "English (US)" },
        { code: "es", name: "Spanish" },
        { code: "latam", name: "Spanish (Latin American)" },
        { code: "gb", name: "English (UK)" },
        { code: "fr", name: "French" },
        { code: "de", name: "German" },
        { code: "pt", name: "Portuguese" },
        { code: "br", name: "Portuguese (Brazil)" },
        { code: "it", name: "Italian" },
        { code: "ru", name: "Russian" },
        { code: "jp", name: "Japanese" },
        { code: "kr", name: "Korean" },
        { code: "cn", name: "Chinese" },
        { code: "pl", name: "Polish" },
        { code: "nl", name: "Dutch" },
        { code: "se", name: "Swedish" },
        { code: "no", name: "Norwegian" },
        { code: "dk", name: "Danish" },
        { code: "fi", name: "Finnish" },
        { code: "tr", name: "Turkish" },
        { code: "ara", name: "Arabic" }
    ]

    property string _lastEvalLua: ""
    property string _lastFileLua: ""
    property bool _bootSynced: false
    property bool _refreshPending: false

    function displayCodeFor(layoutCode) {
        if (!layoutCode)
            return "?";
        const key = String(layoutCode).trim().toLowerCase();
        if (!key)
            return "?";
        if (root._isoMap[key])
            return root._isoMap[key];
        return key.toUpperCase().slice(0, 3);
    }

    function layoutNameFor(layoutCode) {
        const key = String(layoutCode || "").trim().toLowerCase();
        for (let i = 0; i < root.availableLayouts.length; i++) {
            if (root.availableLayouts[i].code === key)
                return root.availableLayouts[i].name;
        }
        return key.toUpperCase();
    }

    function variantsForLayout(layoutCode) {
        const key = String(layoutCode || "").trim().toLowerCase();
        const list = [{ code: "", name: "Default" }];
        const entries = root.variantsByLayout[key];
        if (Array.isArray(entries)) {
            for (let i = 0; i < entries.length; i++)
                list.push(entries[i]);
        }
        return list;
    }

    function switchOptionLabel(code) {
        for (let i = 0; i < root.switchOptionPresets.length; i++) {
            if (root.switchOptionPresets[i].code === code)
                return root.switchOptionPresets[i].name;
        }
        return code || "None";
    }

    function _extractSwitchOption(optionsStr) {
        const parts = String(optionsStr || "").split(",").map((s) => {
            return s.trim();
        }).filter((s) => {
            return s.length > 0;
        });
        for (let i = 0; i < parts.length; i++) {
            if (parts[i].indexOf("grp:") === 0)
                return parts[i];
        }
        return "";
    }

    function _mergeSwitchOption(existingOptions, switchOption) {
        const kept = String(existingOptions || "").split(",").map((s) => {
            return s.trim();
        }).filter((s) => {
            return s.length > 0 && s.indexOf("grp:") !== 0;
        });
        const cleanSwitch = String(switchOption || "").trim();
        if (cleanSwitch.length > 0)
            kept.push(cleanSwitch);
        return kept.join(",");
    }

    function _escapeLua(str) {
        return String(str || "").replace(/\\/g, "\\\\").replace(/"/g, '\\"').replace(/\n/g, "");
    }

    function refresh() {
        if (!isHyprland)
            return ;
        if (devicesProc.running) {
            root._refreshPending = true;
            return ;
        }
        devicesProc.running = true;
    }

    function cycleLayout() {
        if (!isHyprland)
            return ;
        Quickshell.execDetached(["hyprctl", "switchxkblayout", "all", "next"]);
        postSwitchRefreshTimer.restart();
    }

    function setLayoutIndex(index) {
        if (!isHyprland)
            return ;
        const idx = Math.max(0, Math.min(Math.max(0, root.configuredLayouts.length - 1), parseInt(index, 10) || 0));
        Quickshell.execDetached(["hyprctl", "switchxkblayout", "all", String(idx)]);
        postSwitchRefreshTimer.restart();
    }

    function _isUsableLayout(layoutCode) {
        const code = String(layoutCode || "").trim();
        if (!code)
            return false;
        const symKeys = Object.keys(root._validSymbols || {});
        if (root.catalogLoaded && symKeys.length > 0)
            return !!root._validSymbols[code];
        return code !== "custom";
    }

    function _saveAndApply(layouts, variants, model, switchOption) {
        const cleanLayouts = [];
        const cleanVariants = [];
        for (let i = 0; i < layouts.length; i++) {
            const code = String(layouts[i] || "").trim();
            if (code.length > 0 && root._isUsableLayout(code)) {
                cleanLayouts.push(code);
                cleanVariants.push(variants && variants[i] ? String(variants[i]).trim() : "");
            }
        }
        if (cleanLayouts.length === 0)
            return ;

        const cleanModel = String(model || "").trim();
        const cleanSwitch = String(switchOption || "").trim();

        Config.pauseAutoSave = true;
        Config.updateKey("keyboard.layouts", cleanLayouts);
        Config.updateKey("keyboard.variants", cleanVariants);
        Config.updateKey("keyboard.model", cleanModel);
        Config.updateKey("keyboard.switchOption", cleanSwitch);
        Config.pauseAutoSave = false;

        root.applyToHyprland(cleanLayouts, cleanVariants, cleanModel, cleanSwitch, true);
    }

    function addLayout(layoutCode) {
        const code = String(layoutCode || "").trim();
        if (!code)
            return ;
        const nextLayouts = root.configuredLayouts.slice();
        const nextVariants = root.configuredVariants.slice();
        if (nextLayouts.indexOf(code) !== -1) {
            root.setLayoutIndex(nextLayouts.indexOf(code));
            return ;
        }
        nextLayouts.push(code);
        nextVariants.push("");
        root._saveAndApply(nextLayouts, nextVariants, root.configuredModel, root.configuredSwitchOption);
    }

    function removeLayoutAt(index) {
        if (root.configuredLayouts.length <= 1)
            return ;
        if (index < 0 || index >= root.configuredLayouts.length)
            return ;
        const nextLayouts = root.configuredLayouts.slice();
        const nextVariants = root.configuredVariants.slice();
        nextLayouts.splice(index, 1);
        nextVariants.splice(index, 1);
        root._saveAndApply(nextLayouts, nextVariants, root.configuredModel, root.configuredSwitchOption);
    }

    function setVariantForIndex(index, variantCode) {
        if (index < 0 || index >= root.configuredLayouts.length)
            return ;
        const nextLayouts = root.configuredLayouts.slice();
        const nextVariants = root.configuredVariants.slice();
        nextVariants[index] = String(variantCode || "").trim();
        root._saveAndApply(nextLayouts, nextVariants, root.configuredModel, root.configuredSwitchOption);
    }

    function setModel(modelCode) {
        if (root.configuredLayouts.length === 0)
            return ;
        root._saveAndApply(root.configuredLayouts, root.configuredVariants, modelCode, root.configuredSwitchOption);
    }

    function setSwitchOption(optionCode) {
        if (root.configuredLayouts.length === 0)
            return ;
        root._saveAndApply(root.configuredLayouts, root.configuredVariants, root.configuredModel, optionCode);
    }

    function setWidgetStyle(styleCode) {
        const valid = (styleCode === "icon" || styleCode === "inline" || styleCode === "minimal") ? styleCode : "icon";
        Config.updateKey("keyboard.widgetStyle", valid);
    }

    function applyToHyprland(layouts, variants, model, switchOption, persistFile) {
        if (!isHyprland || !layouts || layouts.length === 0)
            return ;

        const layoutStr = layouts.join(",");
        const hasVariant = variants.some((v) => {
            return v && v.length > 0;
        });
        const variantStr = hasVariant ? variants.join(",") : "";
        const modelStr = String(model || "");
        const optionsStr = root._mergeSwitchOption(root.liveOptions, switchOption);

        const evalLua = 'hl.config({ input = { kb_layout = "' + root._escapeLua(layoutStr)
            + '", kb_variant = "' + root._escapeLua(variantStr)
            + '", kb_model = "' + root._escapeLua(modelStr)
            + '", kb_options = "' + root._escapeLua(optionsStr) + '" } })';

        if (evalLua !== root._lastEvalLua) {
            root._lastEvalLua = evalLua;
            Quickshell.execDetached(["hyprctl", "eval", evalLua]);
            postSwitchRefreshTimer.restart();
        }

        if (!persistFile)
            return ;

        const fileLua = '-- Generated by Quickshell Keyboard Settings\n'
            + 'hl.config({\n'
            + '\tinput = {\n'
            + '\t\tkb_layout = "' + root._escapeLua(layoutStr) + '",\n'
            + '\t\tkb_variant = "' + root._escapeLua(variantStr) + '",\n'
            + '\t\tkb_model = "' + root._escapeLua(modelStr) + '",\n'
            + '\t\tkb_options = "' + root._escapeLua(optionsStr) + '",\n'
            + '\t},\n'
            + '})\n';

        if (fileLua === root._lastFileLua)
            return ;
        root._lastFileLua = fileLua;

        const homeDir = Quickshell.env("HOME") || "";
        const script =
            'write_if_changed() { ' +
            '  target="$1"; content="$2"; tmp="${target}.tmp.$$"; ' +
            '  printf "%s" "$content" > "$tmp"; ' +
            '  if [ -f "$target" ] && cmp -s "$tmp" "$target"; then rm -f "$tmp"; else mv -f "$tmp" "$target"; fi; ' +
            '}; ' +
            'mkdir -p "$1/.config/hypr/custom"; ' +
            'write_if_changed "$1/.config/hypr/custom/keyboard.lua" "$2"';
        Quickshell.execDetached(["sh", "-c", script, "hypr-kb-sync", homeDir, fileLua]);
    }

    function _syncBootConfig() {
        if (root._bootSynced || !isHyprland || !Config.initialized)
            return ;
        root._bootSynced = true;
        const cfg = Config.settings ? Config.settings.keyboard : null;
        if (cfg && Array.isArray(cfg.layouts) && cfg.layouts.length > 0) {
            const rawVars = Array.isArray(cfg.variants) ? cfg.variants : [];
            const validLayouts = [];
            const validVariants = [];
            for (let i = 0; i < cfg.layouts.length; i++) {
                const code = String(cfg.layouts[i] || "").trim();
                if (code.length > 0 && root._isUsableLayout(code)) {
                    validLayouts.push(code);
                    validVariants.push(rawVars[i] ? String(rawVars[i]).trim() : "");
                }
            }
            if (validLayouts.length > 0)
                root.applyToHyprland(validLayouts, validVariants, cfg.model || "", cfg.switchOption || "", true);
        }
        root.refresh();
    }

    function _parseXkbLst(text) {
        const layouts = [];
        const variants = {};
        const symbolSet = {};
        let hasSymbols = false;
        let section = "";
        const lines = String(text || "").split("\n");
        for (let i = 0; i < lines.length; i++) {
            const line = lines[i];
            if (!line || line.trim() === "")
                continue;
            if (line.charAt(0) === "!") {
                section = line.slice(1).trim().toLowerCase();
                continue;
            }
            if (section === "symbols") {
                const sym = line.trim();
                if (sym.length > 0) {
                    symbolSet[sym] = true;
                    hasSymbols = true;
                }
            } else if (section === "layout") {
                const m = line.match(/^\s+([A-Za-z0-9_+-]+)\s+(.+?)\s*$/);
                if (m) {
                    const code = m[1];
                    if (hasSymbols ? !symbolSet[code] : code === "custom")
                        continue;
                    layouts.push({ code: code, name: m[2] });
                }
            } else if (section === "variant") {
                const m = line.match(/^\s+([A-Za-z0-9_+-]+)\s+([A-Za-z0-9_+-]+):\s*(.+?)\s*$/);
                if (m) {
                    const layoutCode = m[2];
                    if (hasSymbols ? !symbolSet[layoutCode] : layoutCode === "custom")
                        continue;
                    if (!variants[layoutCode])
                        variants[layoutCode] = [];
                    variants[layoutCode].push({ code: m[1], name: m[3] });
                }
            }
        }
        layouts.sort((a, b) => {
            return a.name.localeCompare(b.name);
        });
        for (const k in variants) {
            variants[k].sort((a, b) => {
                return a.name.localeCompare(b.name);
            });
        }
        return { layouts: layouts, variants: variants, symbols: symbolSet };
    }

    onIsHyprlandChanged: {
        if (isHyprland) {
            root.refresh();
            root._syncBootConfig();
        }
    }

    Component.onCompleted: {
        catalogProc.running = true;
        if (isHyprland) {
            root.refresh();
            root._syncBootConfig();
        }
    }

    Connections {
        target: Config
        function onInitializedChanged() {
            if (Config.initialized)
                root._syncBootConfig();
        }
    }

    Connections {
        target: isHyprland ? QH.Hyprland : null
        function onRawEvent(event) {
            if (!event || !event.name)
                return ;
            if (event.name.indexOf("activelayout") !== -1 || event.name === "configreloaded")
                root.refresh();
        }
    }

    Timer {
        id: postSwitchRefreshTimer

        interval: 120
        repeat: false
        onTriggered: root.refresh()
    }

    Process {
        id: devicesProc

        running: false
        command: ["hyprctl", "devices", "-j"]
        onExited: {
            if (root._refreshPending) {
                root._refreshPending = false;
                Qt.callLater(root.refresh);
            }
        }

        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const devices = JSON.parse(this.text || "{}");
                    const keyboards = Array.isArray(devices.keyboards) ? devices.keyboards : [];
                    const kb = keyboards.find((k) => {
                        return k && k.main;
                    }) || keyboards[0];
                    if (!kb)
                        return ;
                    const layouts = String(kb.layout || "").split(",").map((s) => {
                        return s.trim();
                    }).filter((s) => {
                        return s.length > 0;
                    });
                    const rawVariants = String(kb.variant || "").split(",").map((s) => {
                        return s.trim();
                    });
                    const variants = [];
                    for (let i = 0; i < layouts.length; i++)
                        variants.push(rawVariants[i] || "");
                    const idx = Math.max(0, parseInt(kb.active_layout_index, 10) || 0);
                    const curLayout = layouts[idx] || layouts[0] || "";
                    const curVariant = variants[idx] || "";
                    const curKeymap = String(kb.active_keymap || "");
                    const curCaps = !!kb.capsLock;
                    const curCode = curLayout ? root.displayCodeFor(curLayout) : (curKeymap ? curKeymap.toUpperCase().slice(0, 2) : "?");
                    const curModel = String(kb.model || "");
                    const curOptions = String(kb.options || "");

                    Qt.callLater(() => {
                        root.liveLayouts = layouts;
                        root.liveVariants = variants;
                        root.liveModel = curModel;
                        root.liveOptions = curOptions;
                        root.activeIndex = idx;
                        root.activeLayout = curLayout;
                        root.activeVariant = curVariant;
                        root.activeKeymap = curKeymap;
                        root.capsLock = curCaps;
                        root.activeCode = curCode;
                    });
                } catch (e) {
                    console.warn("[Keyboard] Failed to parse hyprctl devices:", e);
                }
            }
        }
    }

    Process {
        id: catalogProc

        running: false
        command: ["sh", "-c",
            'for d in "${XKB_CONFIG_ROOT:-}" /run/current-system/sw/share/X11/xkb /usr/share/X11/xkb; do ' +
            '  [ -n "$d" ] || continue; ' +
            '  f=""; ' +
            '  if [ -r "$d/rules/base.lst" ]; then f="$d/rules/base.lst"; ' +
            '  elif [ -r "$d/rules/evdev.lst" ]; then f="$d/rules/evdev.lst"; fi; ' +
            '  if [ -n "$f" ]; then ' +
            '    if [ -d "$d/symbols" ]; then ' +
            '      echo "! symbols"; ' +
            '      for s in "$d/symbols"/* "${XDG_CONFIG_HOME:-$HOME/.config}/xkb/symbols"/*; do ' +
            '        [ -f "$s" ] && printf "  %s\\n" "${s##*/}"; ' +
            '      done; ' +
            '    fi; ' +
            '    cat "$f"; exit 0; ' +
            '  fi; ' +
            'done; ' +
            'if command -v localectl >/dev/null 2>&1; then ' +
            '  echo "! layout"; ' +
            '  localectl list-x11-keymap-layouts 2>/dev/null | while read -r l; do [ -n "$l" ] && [ "$l" != "custom" ] && printf "  %s %s\\n" "$l" "$l"; done; ' +
            'fi']

        stdout: StdioCollector {
            onStreamFinished: {
                const parsed = root._parseXkbLst(this.text);
                Qt.callLater(() => {
                    root._validSymbols = parsed.symbols || ({});
                    root.availableLayouts = parsed.layouts.length > 0 ? parsed.layouts : root._fallbackLayouts;
                    root.variantsByLayout = parsed.variants;
                    root.catalogLoaded = true;
                });
            }
        }
    }
}
