import QtQuick
import QtQuick.Controls

// Compact icon-only action button with smooth hover surface, pointer cursor,
// tooltip, and visible keyboard focus ring.
Button {
    id: control

    required property string iconName
    property string tooltipText: ""
    property color iconColor: theme.foreground
    property int iconSize: 16

    implicitWidth: 32
    implicitHeight: 32
    padding: 0
    focusPolicy: Qt.TabFocus

    ToolTip.visible: hovered && tooltipText !== ""
    ToolTip.text: tooltipText
    ToolTip.delay: 350

    HoverHandler {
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
        color: control.down
            ? Qt.rgba(theme.foreground.r, theme.foreground.g, theme.foreground.b, 0.14)
            : control.hovered
                ? Qt.rgba(theme.foreground.r, theme.foreground.g, theme.foreground.b, 0.08)
                : "transparent"
        border.color: control.visualFocus ? theme.accent : "transparent"
        border.width: control.visualFocus ? 1.5 : 0

        Behavior on color { ColorAnimation { duration: 140 } }
    }
}
