import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

// Refined button primitive built on AbstractButton (avoiding Material Button's
// vertical insets/padding that push text off-center), with primary/secondary/
// danger/ghost variants, optional leading vector icon, and focus ring.
AbstractButton {
    id: control

    property bool primary: false
    property bool danger: false
    property bool ghost: false
    property string iconName: ""
    property int iconSize: 15

    implicitHeight: 40
    implicitWidth: Math.max(control.text === "" ? 40 : 84, contentRow.implicitWidth + leftPadding + rightPadding)
    leftPadding: 14
    rightPadding: 14
    topPadding: 0
    bottomPadding: 0
    topInset: 0
    bottomInset: 0
    leftInset: 0
    rightInset: 0
    hoverEnabled: true
    focusPolicy: Qt.TabFocus

    readonly property color fgColor: !control.enabled
        ? (theme.colors.muted || theme.foreground)
        : control.primary
            ? theme.accentForeground
            : control.danger
                ? "#FFFFFF"
                : theme.foreground

    HoverHandler {
        cursorShape: control.enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
    }

    contentItem: RowLayout {
        id: contentRow
        spacing: 7
        Item { Layout.fillWidth: true }
        AppIcon {
            visible: control.iconName !== ""
            Layout.preferredWidth: control.iconSize
            Layout.preferredHeight: control.iconSize
            Layout.alignment: Qt.AlignVCenter
            name: control.iconName
            color: control.fgColor
            opacity: control.enabled ? 1.0 : 0.5
        }
        Label {
            visible: control.text !== ""
            text: control.text
            font.pixelSize: 13
            font.weight: control.primary || control.danger ? Font.DemiBold : Font.Medium
            color: control.fgColor
            opacity: control.enabled ? 1.0 : 0.55
            elide: Text.ElideRight
            Layout.alignment: Qt.AlignVCenter
        }
        Item { Layout.fillWidth: true }
    }

    background: Rectangle {
        radius: Math.min(6, theme.radius + 2)
        color: {
            if (control.primary) {
                if (!control.enabled)
                    return Qt.rgba(theme.foreground.r, theme.foreground.g, theme.foreground.b, 0.08)
                return control.down ? Qt.darker(theme.accent, 1.12)
                     : control.hovered ? Qt.lighter(theme.accent, 1.07) : theme.accent
            }
            if (control.danger) {
                const red = theme.colors.red || "#E53935"
                return control.down ? Qt.darker(red, 1.15)
                     : control.hovered ? Qt.lighter(red, 1.08) : red
            }
            if (control.ghost) {
                return control.down
                    ? Qt.rgba(theme.foreground.r, theme.foreground.g, theme.foreground.b, 0.18)
                    : control.hovered
                        ? Qt.rgba(theme.foreground.r, theme.foreground.g, theme.foreground.b, 0.12)
                        : "transparent"
            }
            return control.down
                ? Qt.rgba(theme.foreground.r, theme.foreground.g, theme.foreground.b, 0.19)
                : control.hovered
                    ? Qt.rgba(theme.foreground.r, theme.foreground.g, theme.foreground.b, 0.13)
                    : Qt.rgba(theme.foreground.r, theme.foreground.g, theme.foreground.b, theme.light ? 0.05 : 0.06)
        }
        border.color: control.visualFocus
            ? (control.primary ? theme.foreground : theme.accent)
            : (control.primary || control.danger || control.ghost)
                ? "transparent"
                : Qt.rgba(theme.foreground.r, theme.foreground.g, theme.foreground.b, theme.light ? 0.12 : 0.11)
        border.width: control.visualFocus ? 1.5 : 1

        Behavior on color { ColorAnimation { duration: 140 } }
    }
}
