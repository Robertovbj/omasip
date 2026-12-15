import QtQuick
import QtQuick.Controls

// Compact icon-only action button built on AbstractButton (avoiding Material
// Button's 64px minimum width inset) so the hover surface centers squarely
// around the icon.
AbstractButton {
    id: control

    required property string iconName
    property string tooltipText: ""
    property color iconColor: theme.foreground
    property int iconSize: 16

    implicitWidth: 32
    implicitHeight: 32
    padding: 0
    topInset: 0
    bottomInset: 0
    leftInset: 0
    rightInset: 0
    focusPolicy: Qt.TabFocus

    ToolTip.visible: hoverHandler.hovered && tooltipText !== ""
    ToolTip.text: tooltipText
    ToolTip.delay: 350

    HoverHandler {
        id: hoverHandler
        cursorShape: control.enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
    }

    contentItem: Item {
        AppIcon {
            anchors.centerIn: parent
            width: control.iconSize
            height: control.iconSize
            name: control.iconName
            color: control.enabled ? control.iconColor : (theme.colors.muted || theme.foreground)
            opacity: control.enabled ? 1.0 : 0.45
        }
    }

    background: Rectangle {
        radius: Math.min(6, theme.radius + 2)
        color: !control.enabled
            ? "transparent"
            : control.down
                ? Qt.rgba(theme.foreground.r, theme.foreground.g, theme.foreground.b, 0.20)
                : hoverHandler.hovered
                    ? Qt.rgba(theme.foreground.r, theme.foreground.g, theme.foreground.b, 0.14)
                    : "transparent"
        border.color: control.visualFocus ? theme.accent : "transparent"
        border.width: control.visualFocus ? 1.5 : 0

        Behavior on color { ColorAnimation { duration: 120 } }
    }
}
