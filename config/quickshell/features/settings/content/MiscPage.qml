import QtQuick
import QtQuick.Controls
import QtQuick.Dialogs
import QtQuick.Effects
import QtQuick.Layouts
import QtQuick.Templates as T
import Quickshell
import Quickshell.Io
import Quickshell.Widgets
import qs.core
import qs.features
import qs.features.common
import qs.features.settings
import qs.features.settings.content
import qs.features.settings.content.generics
import qs.services

Item {
    id: root

    property var availableScreens: {
        let list = [];
        if (Quickshell.screens) {
            for (let i = 0; i < Quickshell.screens.length; i++) {
                if (Quickshell.screens[i] && Quickshell.screens[i].name)
                    list.push(Quickshell.screens[i].name);

            }
        }
        return list;
    }
    property var availableEncoders: []
    property var _tempEncoders: []
    property string kbSearchQuery: ""

    readonly property var filteredAvailableLayouts: {
        const all = Array.isArray(Keyboard.availableLayouts) ? Keyboard.availableLayouts : [];
        const active = Array.isArray(Keyboard.configuredLayouts) ? Keyboard.configuredLayouts : [];
        const q = String(root.kbSearchQuery || "").trim().toLowerCase();
        const result = [];
        for (let i = 0; i < all.length; i++) {
            const item = all[i];
            if (!item || !item.code)
                continue;
            if (active.indexOf(item.code) !== -1)
                continue;
            const codeLower = String(item.code).toLowerCase();
            const nameLower = String(item.name || "").toLowerCase();
            const isoLower = Keyboard.displayCodeFor(item.code).toLowerCase();
            if (q.length === 0 || nameLower.indexOf(q) !== -1 || codeLower.indexOf(q) !== -1 || isoLower.indexOf(q) !== -1) {
                result.push({
                    code: item.code,
                    name: item.name || item.code,
                    label: (item.name || item.code) + " (" + item.code + ")"
                });
            }
        }
        return result;
    }
    readonly property var filteredLayoutLabels: {
        const labels = [];
        for (let i = 0; i < root.filteredAvailableLayouts.length; i++)
            labels.push(root.filteredAvailableLayouts[i].label);
        return labels;
    }
    readonly property var activeLayoutVariants: {
        const _loaded = Keyboard.catalogLoaded;
        const _map = Keyboard.variantsByLayout;
        return Keyboard.variantsForLayout(Keyboard.activeLayout);
    }
    readonly property var activeVariantLabels: {
        const labels = [];
        for (let i = 0; i < root.activeLayoutVariants.length; i++)
            labels.push(root.activeLayoutVariants[i].name);
        return labels;
    }
    readonly property var modelLabels: {
        const labels = [];
        for (let i = 0; i < Keyboard.modelPresets.length; i++)
            labels.push(Keyboard.modelPresets[i].name);
        return labels;
    }
    readonly property var switchOptionLabels: {
        const labels = [];
        for (let i = 0; i < Keyboard.switchOptionPresets.length; i++)
            labels.push(Keyboard.switchOptionPresets[i].name);
        return labels;
    }
    readonly property var widgetStyleLabels: {
        const labels = [];
        for (let i = 0; i < Keyboard.widgetStylePresets.length; i++)
            labels.push(Keyboard.widgetStylePresets[i].name);
        return labels;
    }

    Item {
        id: pageWrapper

        width: parent.width - 30
        height: parent.height - 60
        anchors.top: parent.top
        anchors.topMargin: (parent.height / 2) - (height / 2)
        anchors.left: parent.left
        anchors.leftMargin: (parent.width / 2) - (width / 2)

        ScrollView {
            anchors.fill: parent
            ScrollBar.horizontal.policy: ScrollBar.AlwaysOff
            ScrollBar.vertical.policy: ScrollBar.AlwaysOff

            ColumnLayout {
                width: pageWrapper.width - 20
                spacing: 10

                GenericTitle {
                    Layout.alignment: Qt.AlignLeft | Qt.AlignTop
                    Layout.preferredHeight: 20
                    Layout.topMargin: 10
                    text: "Miscellaneous"
                    iconCode: "flare"
                }

                GenericSeperator {
                    Layout.alignment: Qt.AlignHCenter | Qt.AlignVCenter
                    Layout.topMargin: 5
                    Layout.preferredWidth: pageWrapper.width
                    Layout.preferredHeight: 3
                }

                GenericToggleOption {
                    message: "Nightmode on Startup"
                    option: !!(Config.settings && Config.settings.nightmodeOnStartup)
                    toRun: () => {
                        let newValue = !(Config.settings && Config.settings.nightmodeOnStartup);
                        Config.updateKey("nightmodeOnStartup", newValue);
                        return newValue;
                    }
                    withIcon: true
                    iconCode: "brightness_3"
                }

                GenericNumberOption {
                    message: "Nightmode colour temperature"
                    value: Nightmode.targetTemp
                    maxValue: 10000
                    minValue: 1000
                    amountIncrease: () => {
                        let current = Nightmode.targetTemp;
                        if (current < 10000) {
                            let nextVal = String(Math.min(10000, current + 500));
                            Config.updateKey("nightmodeColourTemp", nextVal);
                        }
                    }
                    amountDecrease: () => {
                        let current = Nightmode.targetTemp;
                        if (current > 1000) {
                            let nextVal = String(Math.max(1000, current - 500));
                            Config.updateKey("nightmodeColourTemp", nextVal);
                        }
                    }
                    isFloat: false
                    withIcon: true
                    iconCode: "device_thermostat"
                }

                GenericNumberOption {
                    message: "Eye protection notification interval (minutes)"
                    value: EyeProtection.minutes
                    maxValue: 180
                    minValue: 15
                    amountIncrease: () => {
                        let cur = EyeProtection.minutes;
                        if (cur < 180)
                            Config.updateKey("minutesBetweenHealthNotif", Math.min(180, cur + 5));

                    }
                    amountDecrease: () => {
                        let cur = EyeProtection.minutes;
                        if (cur > 15)
                            Config.updateKey("minutesBetweenHealthNotif", Math.max(15, cur - 5));

                    }
                    isFloat: false
                    withIcon: true
                    iconCode: "visibility"
                }

                GenericTextOption {
                    message: "Weather Location (City, blank = auto)"
                    textValue: (Config.settings && Config.settings.weatherLocation) ? Config.settings.weatherLocation : ""
                    toRun: (text) => {
                        Config.updateKey("weatherLocation", text);
                        return text;
                    }
                    withIcon: true
                    iconCode: "distance"
                }

                GenericTextOption {
                    message: "GitHub Username"
                    textValue: Config.get("misc.githubUsername", "")
                    toRun: (text) => {
                        Config.updateKey("misc.githubUsername", text);
                        return text;
                    }
                    withIcon: true
                    iconCode: "code"
                }

                GenericTitle {
                    Layout.alignment: Qt.AlignLeft | Qt.AlignTop
                    Layout.preferredHeight: 25
                    Layout.topMargin: 25
                    text: "Keyboard"
                    iconCode: "keyboard"
                }

                GenericSeperator {
                    Layout.alignment: Qt.AlignHCenter | Qt.AlignVCenter
                    Layout.topMargin: 5
                    Layout.bottomMargin: 5
                    Layout.preferredWidth: pageWrapper.width
                    Layout.preferredHeight: 3
                }

                ColumnLayout {
                    id: activeLayoutsSection

                    Layout.alignment: Qt.AlignLeft | Qt.AlignTop
                    Layout.preferredWidth: pageWrapper.width
                    spacing: Styling.spacing.md

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: Styling.spacing.xxl

                        Text {
                            Layout.alignment: Qt.AlignLeft | Qt.AlignVCenter
                            text: "translate"
                            font.family: Config.settings.iconFont
                            font.pixelSize: Styling.fontSize.headline
                            color: Qt.alpha(Colours.palette.on_surface, 0.75)
                        }

                        Text {
                            Layout.alignment: Qt.AlignLeft | Qt.AlignVCenter
                            Layout.fillWidth: true
                            text: "Active Languages"
                            font.family: Config.settings.font
                            font.pixelSize: Styling.fontSize.md
                            color: Qt.alpha(Colours.palette.on_surface, 0.9)
                        }

                        Text {
                            Layout.alignment: Qt.AlignRight | Qt.AlignVCenter
                            text: Keyboard.configuredLayouts.length > 1 ? "Click chip to activate" : "Add more languages below"
                            font.family: Config.settings.font
                            font.pixelSize: Styling.fontSize.sm
                            color: Qt.alpha(Colours.palette.on_surface, 0.55)
                        }
                    }

                    Flow {
                        Layout.fillWidth: true
                        Layout.leftMargin: 32
                        spacing: Styling.spacing.md

                        Repeater {
                            model: Keyboard.configuredLayouts

                            StyledRect {
                                id: layoutChip

                                readonly property bool isActive: index === Keyboard.activeIndex
                                readonly property string variantText: (Keyboard.configuredVariants && Keyboard.configuredVariants[index]) ? Keyboard.configuredVariants[index] : ""
                                readonly property bool canRemove: Keyboard.configuredLayouts.length > 1

                                variant: isActive ? "focus" : "internalbg"
                                useDefaultRadius: false
                                radius: Math.max(6, (Config.settings ? Config.settings.borderRadius : 20) - 10)
                                implicitWidth: chipRow.implicitWidth + 20
                                implicitHeight: 34
                                width: implicitWidth
                                height: implicitHeight
                                color: isActive
                                    ? Colours.palette.primary_container
                                    : (chipArea.containsMouse ? Colours.palette.surface_container_highest : Transparency.colorFor("internalbg"))
                                border.width: 1
                                border.color: isActive ? Colours.palette.primary : Qt.alpha(Colours.palette.outline, 0.45)

                                MouseArea {
                                    id: chipArea

                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: Keyboard.setLayoutIndex(index)
                                }

                                RowLayout {
                                    id: chipRow

                                    anchors.centerIn: parent
                                    spacing: Styling.spacing.md

                                    Text {
                                        text: Keyboard.displayCodeFor(modelData)
                                        font.family: Config.settings.font
                                        font.pixelSize: Styling.fontSize.sm
                                        font.weight: Font.Bold
                                        color: layoutChip.isActive ? Colours.palette.on_primary_container : Colours.palette.primary
                                        Layout.alignment: Qt.AlignVCenter
                                    }

                                    Text {
                                        text: {
                                            const name = Keyboard.layoutNameFor(modelData);
                                            const detail = layoutChip.variantText ? (modelData + ":" + layoutChip.variantText) : modelData;
                                            return name + " (" + detail + ")";
                                        }
                                        font.family: Config.settings.font
                                        font.pixelSize: Styling.fontSize.body
                                        color: layoutChip.isActive ? Colours.palette.on_primary_container : Colours.palette.on_surface
                                        Layout.alignment: Qt.AlignVCenter
                                    }

                                    Item {
                                        visible: layoutChip.canRemove
                                        implicitWidth: 18
                                        implicitHeight: 18
                                        Layout.alignment: Qt.AlignVCenter

                                        Text {
                                            anchors.centerIn: parent
                                            text: "close"
                                            font.family: Config.settings.iconFont
                                            font.pixelSize: Styling.fontSize.md
                                            color: removeArea.containsMouse
                                                ? Colours.palette.error
                                                : (layoutChip.isActive ? Colours.palette.on_primary_container : Qt.alpha(Colours.palette.on_surface, 0.7))
                                        }

                                        MouseArea {
                                            id: removeArea

                                            anchors.fill: parent
                                            hoverEnabled: true
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: (mouse) => {
                                                mouse.accepted = true;
                                                Keyboard.removeLayoutAt(index);
                                            }
                                        }
                                    }
                                }

                                Behavior on color {
                                    PropertyAnimation {
                                        duration: Config.settings ? Config.settings.animationSpeed : 150
                                    }
                                }
                            }
                        }
                    }
                }

                RowLayout {
                    id: addLanguageRow

                    spacing: Styling.spacing.xxl
                    Layout.alignment: Qt.AlignLeft | Qt.AlignTop
                    Layout.preferredWidth: pageWrapper.width
                    Layout.preferredHeight: 50

                    Text {
                        Layout.alignment: Qt.AlignLeft | Qt.AlignVCenter
                        text: "add_circle"
                        font.family: Config.settings.iconFont
                        font.pixelSize: Styling.fontSize.headline
                        color: Qt.alpha(Colours.palette.on_surface, 0.75)
                    }

                    Text {
                        Layout.alignment: Qt.AlignLeft | Qt.AlignVCenter
                        Layout.fillWidth: true
                        text: "Add Language"
                        font.family: Config.settings.font
                        font.pixelSize: Styling.fontSize.md
                        color: Qt.alpha(Colours.palette.on_surface, 0.9)
                    }

                    RowLayout {
                        Layout.alignment: Qt.AlignRight | Qt.AlignVCenter
                        spacing: Styling.spacing.md

                        TextField {
                            id: kbSearchInput

                            Layout.preferredWidth: 110
                            Layout.preferredHeight: 32
                            placeholderText: "Filter..."
                            color: Colours.palette.on_surface
                            placeholderTextColor: Qt.alpha(Colours.palette.on_surface, 0.45)
                            font.family: Config.settings.font
                            font.pixelSize: Styling.fontSize.body
                            onTextChanged: root.kbSearchQuery = text
                            onAccepted: {
                                if (root.filteredAvailableLayouts.length > 0 && kbLanguageCombo.currentIndex >= 0) {
                                    const entry = root.filteredAvailableLayouts[kbLanguageCombo.currentIndex];
                                    if (entry && entry.code) {
                                        Keyboard.addLayout(entry.code);
                                        kbSearchInput.text = "";
                                    }
                                }
                            }

                            background: StyledRect {
                                variant: "internalbg"
                                useDefaultRadius: false
                                radius: Math.max(6, (Config.settings ? Config.settings.borderRadius : 20) - 10)
                                border.color: kbSearchInput.activeFocus ? Colours.palette.primary : Qt.alpha(Colours.palette.outline, 0.5)
                                border.width: 1
                            }
                        }

                        T.ComboBox {
                            id: kbLanguageCombo

                            Layout.preferredWidth: 190
                            Layout.preferredHeight: 32
                            model: root.filteredLayoutLabels
                            enabled: root.filteredAvailableLayouts.length > 0
                            currentIndex: root.filteredAvailableLayouts.length > 0 ? 0 : -1

                            Connections {
                                target: root
                                function onFilteredAvailableLayoutsChanged() {
                                    kbLanguageCombo.currentIndex = root.filteredAvailableLayouts.length > 0 ? 0 : -1;
                                }
                            }

                            indicator: Item {
                                x: kbLanguageCombo.width - width - 10
                                anchors.verticalCenter: kbLanguageCombo.verticalCenter
                                width: 16
                                height: 16

                                Text {
                                    anchors.centerIn: parent
                                    text: "expand_more"
                                    font.family: Config.settings.iconFont
                                    font.pixelSize: Styling.fontSize.title
                                    color: Colours.palette.on_surface
                                }
                            }

                            delegate: ItemDelegate {
                                id: kbLangDelegate

                                width: kbLanguageCombo.width - 8
                                implicitHeight: 34
                                anchors.horizontalCenter: parent ? parent.horizontalCenter : undefined

                                contentItem: Text {
                                    leftPadding: 14
                                    rightPadding: 14
                                    text: modelData
                                    color: kbLangDelegate.hovered ? Colours.palette.on_primary : Colours.palette.on_surface
                                    font.family: Config.settings.font
                                    font.pixelSize: Styling.fontSize.body
                                    font.weight: kbLangDelegate.hovered ? Font.Bold : Font.Normal
                                    elide: Text.ElideRight
                                    verticalAlignment: Text.AlignVCenter
                                }

                                background: StyledRect {
                                    variant: "internalbg"
                                    useDefaultRadius: false
                                    border.width: 0
                                    radius: Styling.radius.sm
                                    color: kbLangDelegate.hovered ? Colours.palette.primary : "transparent"
                                }
                            }

                            contentItem: Text {
                                leftPadding: 12
                                rightPadding: 28
                                text: root.filteredAvailableLayouts.length > 0 ? kbLanguageCombo.displayText : "No matches"
                                font.family: Config.settings.font
                                font.pixelSize: Styling.fontSize.body
                                color: root.filteredAvailableLayouts.length > 0 ? Colours.palette.on_surface : Qt.alpha(Colours.palette.on_surface, 0.5)
                                verticalAlignment: Text.AlignVCenter
                                elide: Text.ElideRight
                            }

                            background: StyledRect {
                                variant: kbLanguageCombo.focus ? "focus" : "internalbg"
                                useDefaultRadius: false
                                implicitWidth: 120
                                implicitHeight: 32
                                border.color: kbLanguageCombo.focus ? Colours.palette.primary : Qt.alpha(Colours.palette.outline, 0.5)
                                border.width: 1
                                radius: Math.max(6, (Config.settings ? Config.settings.borderRadius : 20) - 10)
                            }

                            popup: Popup {
                                y: kbLanguageCombo.height + 4
                                width: kbLanguageCombo.width
                                implicitHeight: Math.min(240, contentItem.implicitHeight + 12)
                                padding: 4

                                contentItem: ListView {
                                    clip: true
                                    spacing: Styling.spacing.xs
                                    implicitHeight: contentHeight
                                    model: kbLanguageCombo.popup.visible ? kbLanguageCombo.delegateModel : null
                                    currentIndex: kbLanguageCombo.highlightedIndex

                                    ScrollIndicator.vertical: ScrollIndicator {
                                    }
                                }

                                background: StyledRect {
                                    variant: "popup"
                                    useDefaultRadius: false
                                    border.color: Qt.alpha(Colours.palette.outline, 0.4)
                                    border.width: 1
                                    radius: Math.max(8, (Config.settings ? Config.settings.borderRadius : 20) - 8)
                                }
                            }
                        }

                        StyledRect {
                            id: kbAddBtn

                            property bool hovered: false
                            readonly property bool canAdd: root.filteredAvailableLayouts.length > 0 && kbLanguageCombo.currentIndex >= 0

                            variant: "internalbg"
                            useDefaultRadius: false
                            Layout.preferredWidth: kbAddBtnText.implicitWidth + 24
                            Layout.preferredHeight: 32
                            radius: Math.max(6, (Config.settings ? Config.settings.borderRadius : 20) - 10)
                            opacity: canAdd ? 1.0 : 0.45
                            color: canAdd
                                ? (hovered ? Colours.palette.primary : Colours.palette.primary_container)
                                : Transparency.colorFor("internalbg")
                            border.color: canAdd ? Colours.palette.primary : Qt.alpha(Colours.palette.outline, 0.4)
                            border.width: 1

                            Text {
                                id: kbAddBtnText

                                anchors.centerIn: parent
                                text: "Add"
                                font.family: Config.settings.font
                                font.pixelSize: Styling.fontSize.body
                                font.weight: Font.DemiBold
                                color: kbAddBtn.canAdd
                                    ? (kbAddBtn.hovered ? Colours.palette.on_primary : Colours.palette.on_primary_container)
                                    : Qt.alpha(Colours.palette.on_surface, 0.6)
                            }

                            MouseArea {
                                anchors.fill: parent
                                enabled: kbAddBtn.canAdd
                                hoverEnabled: true
                                cursorShape: kbAddBtn.canAdd ? Qt.PointingHandCursor : Qt.ArrowCursor
                                onEntered: kbAddBtn.hovered = true
                                onExited: kbAddBtn.hovered = false
                                onClicked: {
                                    const entry = root.filteredAvailableLayouts[kbLanguageCombo.currentIndex];
                                    if (entry && entry.code) {
                                        Keyboard.addLayout(entry.code);
                                        kbSearchInput.text = "";
                                    }
                                }
                            }

                            Behavior on color {
                                PropertyAnimation {
                                    duration: 150
                                }
                            }
                        }
                    }
                }

                GenericSelectOption {
                    message: "Layout Variant (" + (Keyboard.activeCode || "?") + ")"
                    options: root.activeVariantLabels
                    currentIndex: {
                        const cur = Keyboard.activeVariant || "";
                        for (let i = 0; i < root.activeLayoutVariants.length; i++) {
                            if (root.activeLayoutVariants[i].code === cur)
                                return i;
                        }
                        return 0;
                    }
                    toRun: (index) => {
                        const entry = root.activeLayoutVariants[index];
                        if (entry !== undefined)
                            Keyboard.setVariantForIndex(Keyboard.activeIndex, entry.code);
                    }
                    withIcon: true
                    iconCode: "tune"
                }

                GenericSelectOption {
                    message: "Keyboard Model"
                    options: root.modelLabels
                    currentIndex: {
                        const cur = Keyboard.configuredModel || "";
                        for (let i = 0; i < Keyboard.modelPresets.length; i++) {
                            if (Keyboard.modelPresets[i].code === cur)
                                return i;
                        }
                        return 0;
                    }
                    toRun: (index) => {
                        const entry = Keyboard.modelPresets[index];
                        if (entry !== undefined)
                            Keyboard.setModel(entry.code);
                    }
                    withIcon: true
                    iconCode: "keyboard"
                }

                GenericSelectOption {
                    message: "Switch Shortcut"
                    options: root.switchOptionLabels
                    currentIndex: {
                        const cur = Keyboard.configuredSwitchOption || "";
                        for (let i = 0; i < Keyboard.switchOptionPresets.length; i++) {
                            if (Keyboard.switchOptionPresets[i].code === cur)
                                return i;
                        }
                        return 0;
                    }
                    toRun: (index) => {
                        const entry = Keyboard.switchOptionPresets[index];
                        if (entry !== undefined)
                            Keyboard.setSwitchOption(entry.code);
                    }
                    withIcon: true
                    iconCode: "swap_horiz"
                }

                GenericSelectOption {
                    message: "Bar Widget Style"
                    options: root.widgetStyleLabels
                    currentIndex: {
                        const cur = Keyboard.widgetStyle || "icon";
                        for (let i = 0; i < Keyboard.widgetStylePresets.length; i++) {
                            if (Keyboard.widgetStylePresets[i].code === cur)
                                return i;
                        }
                        return 0;
                    }
                    toRun: (index) => {
                        const entry = Keyboard.widgetStylePresets[index];
                        if (entry !== undefined)
                            Keyboard.setWidgetStyle(entry.code);
                    }
                    withIcon: true
                    iconCode: "style"
                }

                GenericTitle {
                    Layout.alignment: Qt.AlignLeft | Qt.AlignTop
                    Layout.preferredHeight: 25
                    Layout.topMargin: 25
                    text: "Screen Recorder"
                    iconCode: "screen_record"
                }

                GenericSeperator {
                    Layout.alignment: Qt.AlignHCenter | Qt.AlignVCenter
                    Layout.topMargin: 5
                    Layout.bottomMargin: 5
                    Layout.preferredWidth: pageWrapper.width
                    Layout.preferredHeight: 3
                }

                GenericSelectOption {
                    message: "Target Monitor / Screen"
                    options: root.availableScreens
                    currentIndex: {
                        let cur = (Config.settings && Config.settings.recorder && Config.settings.recorder.screen) ? Config.settings.recorder.screen : "";
                        let idx = root.availableScreens.indexOf(cur);
                        return idx >= 0 ? idx : 0;
                    }
                    toRun: (index) => {
                        let selected = root.availableScreens[index];
                        Config.updateKey("recorder.screen", selected);
                    }
                    withIcon: true
                    iconCode: "monitor"
                }

                RowLayout {
                    id: folderRow

                    spacing: Styling.spacing.xxl
                    Layout.alignment: Qt.AlignLeft | Qt.AlignTop
                    Layout.preferredWidth: pageWrapper.width
                    Layout.preferredHeight: 50

                    Text {
                        Layout.alignment: Qt.AlignLeft | Qt.AlignVCenter
                        text: "folder"
                        font.family: Config.settings.iconFont
                        font.pixelSize: Styling.fontSize.headline
                        color: Qt.alpha(Colours.palette.on_surface, 0.75)
                    }

                    Text {
                        Layout.alignment: Qt.AlignLeft | Qt.AlignVCenter
                        Layout.fillWidth: true
                        text: "Video Output Directory"
                        font.family: Config.settings.font
                        font.pixelSize: Styling.fontSize.md
                        color: Qt.alpha(Colours.palette.on_surface, 0.9)
                    }

                    RowLayout {
                        Layout.alignment: Qt.AlignRight | Qt.AlignVCenter
                        spacing: Styling.spacing.md

                        TextField {
                            id: dirInput

                            Layout.preferredWidth: 160
                            Layout.preferredHeight: 32
                            text: Config.get("recorder.output_loc", "~/Videos")
                            placeholderText: "~/Videos"
                            color: Colours.palette.on_surface
                            font.family: Config.settings.font
                            font.pixelSize: Styling.fontSize.body
                            onTextEdited: {
                                Config.updateKey("recorder.output_loc", text);
                            }

                            background: StyledRect {
                                variant: "internalbg"
                                radius: Math.max(4, Config.get("borderRadius", 20) - 12)
                                border.color: dirInput.activeFocus ? Colours.palette.primary : Qt.alpha(Colours.palette.outline, 0.5)
                                border.width: 1
                            }

                        }

                        StyledRect {
                            id: browseBtn

                            property bool hovered: false

                            variant: "internalbg"
                            Layout.preferredWidth: 34
                            Layout.preferredHeight: 32
                            radius: Math.max(4, Config.get("borderRadius", 20) - 12)
                            color: hovered ? Transparency.colorFor("popup", Colours.palette.surface_container_highest) : Transparency.colorFor("pane")
                            border.color: Qt.alpha(Colours.palette.outline, 0.5)
                            border.width: 1

                            Text {
                                anchors.centerIn: parent
                                text: "folder_open"
                                font.family: Config.settings.iconFont
                                font.pixelSize: Styling.fontSize.title
                                color: Colours.palette.primary
                            }

                            MouseArea {
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onEntered: browseBtn.hovered = true
                                onExited: browseBtn.hovered = false
                                onClicked: {
                                    IPCLoader.toggleSettings();
                                    Recorder.openFolderPicker();
                                }
                            }

                            Behavior on color {
                                PropertyAnimation {
                                    duration: 150
                                }

                            }

                        }

                        StyledRect {
                            id: openThunarBtn

                            property bool hovered: false

                            variant: "internalbg"
                            Layout.preferredWidth: 34
                            Layout.preferredHeight: 32
                            radius: Math.max(4, Config.get("borderRadius", 20) - 12)
                            color: hovered ? Colours.palette.surface_container_highest : Colours.palette.surface_container
                            border.color: Qt.alpha(Colours.palette.outline, 0.5)
                            border.width: 1

                            Text {
                                anchors.centerIn: parent
                                text: "launch"
                                font.family: Config.settings.iconFont
                                font.pixelSize: Styling.fontSize.title
                                color: Colours.palette.primary
                            }

                            MouseArea {
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onEntered: openThunarBtn.hovered = true
                                onExited: openThunarBtn.hovered = false
                                onClicked: {
                                    let loc = Config.get("recorder.output_loc", "~/Videos");
                                    let path = loc.startsWith("/") ? loc : `${Quickshell.env("HOME")}/${loc.replace(/^~\//, "")}`;
                                    Quickshell.execDetached(["thunar", path]);
                                }
                            }

                            Behavior on color {
                                PropertyAnimation {
                                    duration: 150
                                }

                            }

                        }

                    }

                }

                GenericSelectOption {
                    message: "Video Encoder"
                    options: root.availableEncoders
                    currentIndex: {
                        let cur = Config.get("recorder.encoder", "libx264");
                        let idx = root.availableEncoders.indexOf(cur);
                        return idx >= 0 ? idx : 0;
                    }
                    toRun: (index) => {
                        let selected = root.availableEncoders[index];
                        if (selected)
                            Config.updateKey("recorder.encoder", selected);

                    }
                    withIcon: true
                    iconCode: "movie"
                }

                GenericSelectOption {
                    message: "Recording Framerate (FPS)"
                    options: ["30 fps", "60 fps", "120 fps"]
                    currentIndex: {
                        let cur = Config.get("recorder.fps", 60);
                        if (cur === 30)
                            return 0;

                        if (cur === 120)
                            return 2;

                        return 1;
                    }
                    toRun: (index) => {
                        let fpsMap = [30, 60, 120];
                        let val = fpsMap[index] || 60;
                        Config.updateKey("recorder.fps", val);
                        Recorder.fps = val;
                    }
                    withIcon: true
                    iconCode: "speed"
                }

                GenericToggleOption {
                    message: "Record system audio (desktop & media sound)"
                    option: Config.get("recorder.recordSystemAudio", true)
                    toRun: () => {
                        let val = !Config.get("recorder.recordSystemAudio", true);
                        Config.updateKey("recorder.recordSystemAudio", val);
                        Recorder.recordSystemAudio = val;
                        return val;
                    }
                    withIcon: true
                    iconCode: "volume_up"
                }

                GenericToggleOption {
                    message: "Record microphone input"
                    option: Config.get("recorder.recordMicrophone", false)
                    toRun: () => {
                        let val = !Config.get("recorder.recordMicrophone", false);
                        Config.updateKey("recorder.recordMicrophone", val);
                        Recorder.recordMicrophone = val;
                        return val;
                    }
                    withIcon: true
                    iconCode: "mic"
                }

            }

        }

    }

    Process {
        id: encoderDetector

        running: true
        command: ["bash", "-c", "ffmpeg -encoders 2>/dev/null | awk '/^ V/ {print $2}' | grep -E 'x264|x265|vpx|aom|svtav1|rav1e|h264|hevc|av1|vp8|vp9' | sort -u"]
        onExited: (exitCode) => {
            if (root._tempEncoders.length > 0)
                root.availableEncoders = root._tempEncoders;

        }

        stdout: SplitParser {
            onRead: (data) => {
                let e = `${data}`.trim();
                if (e.length > 0 && root._tempEncoders.indexOf(e) === -1)
                    root._tempEncoders.push(e);

            }
        }

    }

}
