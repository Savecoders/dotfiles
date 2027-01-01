import QtQuick
import QtQuick.Layouts
import qs.core
import qs.services

StyledRect {
    id: root

    property bool isVertical: false
    property bool hovered: false
    readonly property string styleMode: Keyboard.widgetStyle
    readonly property bool showIcon: styleMode !== "minimal"
    readonly property bool isInline: styleMode === "inline" && !isVertical
    readonly property bool isHighlighted: hovered || Keyboard.capsLock
    readonly property color contentColor: isHighlighted ? Colours.palette.primary : Colours.palette.on_surface

    readonly property string tooltipText: {
        const keymap = Keyboard.activeKeymap || Keyboard.layoutNameFor(Keyboard.activeLayout) || "Unknown";
        const code = Keyboard.activeCode || "?";
        let text = "Keyboard: " + keymap + " [" + code + "]";
        if (Keyboard.activeVariant)
            text += " • Variant: " + Keyboard.activeVariant;
        if (Keyboard.configuredLayouts && Keyboard.configuredLayouts.length > 1) {
            const labels = [];
            for (let i = 0; i < Keyboard.configuredLayouts.length; i++) {
                const l = Keyboard.configuredLayouts[i];
                labels.push(Keyboard.displayCodeFor(l) + " (" + l + ")");
            }
            text += "\nLayouts: " + labels.join(" • ");
        }
        if (Keyboard.configuredSwitchOption)
            text += "\nShortcut: " + Keyboard.switchOptionLabel(Keyboard.configuredSwitchOption);
        if (Keyboard.capsLock)
            text += "\nCaps Lock: ON";
        text += (Keyboard.configuredLayouts && Keyboard.configuredLayouts.length > 1)
            ? "\nClick to switch layout"
            : "\nAdd languages in Settings → Misc";
        return text;
    }

    variant: "transparent"
    useDefaultRadius: false
    radius: 0
    color: "transparent"
    border.width: 0
    border.color: "transparent"
    implicitWidth: isVertical
        ? Styling.fontSize.display
        : Math.max(28, contentLayout.implicitWidth + Styling.spacing.md)
    implicitHeight: isVertical
        ? (contentLayout.implicitHeight + Styling.spacing.sm)
        : Styling.fontSize.display
    width: implicitWidth
    height: implicitHeight

    Component.onDestruction: Tooltip.hide()

    GridLayout {
        id: contentLayout

        anchors.centerIn: parent
        columns: root.isInline ? 2 : 1
        rows: root.isInline ? 1 : (root.showIcon ? 2 : 1)
        columnSpacing: root.isInline ? Styling.spacing.xs : Styling.spacing.none
        rowSpacing: root.isInline ? Styling.spacing.none : (root.isVertical ? 1 : -1)

        Text {
            visible: root.showIcon
            text: "keyboard"
            font.family: Config.settings ? Config.settings.iconFont : "Material Symbols Rounded"
            font.pixelSize: root.isVertical ? Styling.fontSize.title : Styling.fontSize.lg
            color: root.contentColor
            horizontalAlignment: Text.AlignHCenter
            verticalAlignment: Text.AlignVCenter
            Layout.alignment: Qt.AlignHCenter | Qt.AlignVCenter

            Behavior on color {
                PropertyAnimation {
                    duration: Config.settings ? Config.settings.animationSpeed : 150
                    easing.type: Easing.InSine
                }
            }
        }

        Text {
            text: Keyboard.activeCode || "?"
            font.family: Config.settings ? Config.settings.font : "SF Pro Display"
            font.pixelSize: (root.showIcon && !root.isInline) ? Styling.fontSize.caption : Styling.fontSize.sm
            font.weight: Font.DemiBold
            font.letterSpacing: 0.6
            color: root.contentColor
            horizontalAlignment: Text.AlignHCenter
            verticalAlignment: Text.AlignVCenter
            Layout.alignment: Qt.AlignHCenter | Qt.AlignVCenter

            Behavior on color {
                PropertyAnimation {
                    duration: Config.settings ? Config.settings.animationSpeed : 150
                    easing.type: Easing.InSine
                }
            }
        }
    }

    MouseArea {
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onEntered: {
            root.hovered = true;
            Tooltip.showItem(root, root.tooltipText);
        }
        onExited: {
            root.hovered = false;
            Tooltip.hide();
        }
        onClicked: {
            Tooltip.hide();
            Keyboard.cycleLayout();
        }
    }
}
