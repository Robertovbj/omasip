import QtQuick
import QtQuick.Controls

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

    readonly property real naturalContentWidth:
        (control.iconName !== "" ? control.iconSize : 0)
        + (control.iconName !== "" && control.text !== "" ? 7 : 0)
        + (control.text !== "" ? btnLabel.implicitWidth : 0)

    implicitHeight: 40
    implicitWidth: Math.max(control.text === "" ? 40 : 84, Math.ceil(naturalContentWidth) + leftPadding + rightPadding)
    leftPadding: 14
    rightPadding: 14
    topPadding: 0
    bottomPadding: 0
    topInset: 0
    bottomInset: 0
    leftInset: 0
    rightInset: 0
    focusPolicy: Qt.TabFocus

    readonly property color fgColor: !control.enabled
        ? (theme.colors.muted || theme.foreground)
        : control.primary
            ? theme.accentForeground
            : control.danger
                ? "#FFFFFF"
                : theme.foreground

    HoverHandler {
        id: hoverHandler
        cursorShape: control.enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
    }

    contentItem: Item {
        implicitWidth: contentRow.implicitWidth
        implicitHeight: contentRow.implicitHeight

        Row {
            id: contentRow
            anchors.centerIn: parent
            spacing: 7

            AppIcon {
                visible: control.iconName !== ""
                width: control.iconSize
                height: control.iconSize
                anchors.verticalCenter: parent.verticalCenter
                name: control.iconName
                color: control.fgColor
                opacity: control.enabled ? 1.0 : 0.5
            }
            Label {
                id: btnLabel
                visible: control.text !== ""
                width: Math.min(implicitWidth, Math.max(20, control.availableWidth - (control.iconName !== "" ? control.iconSize + contentRow.spacing : 0)))
                anchors.verticalCenter: parent.verticalCenter
                text: control.text
                font.pixelSize: 13
                font.weight: control.primary || control.danger ? Font.DemiBold : Font.Medium
                color: control.fgColor
                opacity: control.enabled ? 1.0 : 0.55
                elide: Text.ElideRight
                verticalAlignment: Text.AlignVCenter
                topPadding: 0
                bottomPadding: 0
            }
        }
    }

    background: Rectangle {
        radius: Math.min(6, theme.radius + 2)
        color: {
            if (control.primary) {
                if (!control.enabled)
                    return Qt.rgba(theme.foreground.r, theme.foreground.g, theme.foreground.b, 0.08)
                return control.down ? Qt.darker(theme.accent, 1.12)
                     : hoverHandler.hovered ? Qt.lighter(theme.accent, 1.07) : theme.accent
            }
            if (control.danger) {
                const red = theme.colors.red || "#E53935"
                return control.down ? Qt.darker(red, 1.15)
                     : hoverHandler.hovered ? Qt.lighter(red, 1.08) : red
            }
            if (control.ghost) {
                return control.down
                    ? Qt.rgba(theme.foreground.r, theme.foreground.g, theme.foreground.b, 0.18)
                    : hoverHandler.hovered
                        ? Qt.rgba(theme.foreground.r, theme.foreground.g, theme.foreground.b, 0.12)
                        : "transparent"
            }
            return control.down
                ? Qt.rgba(theme.foreground.r, theme.foreground.g, theme.foreground.b, 0.19)
                : hoverHandler.hovered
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
