import QtQuick
import QtQuick.Controls

// Segmented tab switcher in Omarchy's minimal style: subtle outer capsule,
// crisp active pill, smooth hover state, and full keyboard accessibility.
Rectangle {
    id: control

    property var options: []
    property int currentIndex: 0

    signal picked(int index)

    implicitHeight: 34
    radius: Math.min(6, theme.radius + 2)
    color: Qt.rgba(theme.foreground.r, theme.foreground.g, theme.foreground.b, theme.light ? 0.05 : 0.06)
    border.color: activeFocus ? theme.accent : Qt.rgba(theme.foreground.r, theme.foreground.g, theme.foreground.b, theme.light ? 0.10 : 0.10)
    border.width: activeFocus ? 1.5 : 1
    activeFocusOnTab: true

    Keys.onLeftPressed: event => {
        if (options.length > 0) {
            currentIndex = (currentIndex - 1 + options.length) % options.length
            picked(currentIndex)
            event.accepted = true
        }
    }
    Keys.onRightPressed: event => {
        if (options.length > 0) {
            currentIndex = (currentIndex + 1) % options.length
            picked(currentIndex)
            event.accepted = true
        }
    }

    Row {
        anchors.fill: parent
        anchors.margins: 3
        spacing: 2

        Repeater {
            model: control.options
            delegate: Rectangle {
                id: segment
                required property int index
                required property string modelData
                readonly property bool active: control.currentIndex === index

                width: (control.width - 6 - Math.max(0, control.options.length - 1) * 2) / Math.max(1, control.options.length)
                height: parent.height
                radius: Math.min(4, theme.radius + 1)
                color: active
                    ? theme.accent
                    : segHover.hovered
                        ? Qt.rgba(theme.foreground.r, theme.foreground.g, theme.foreground.b, 0.07)
                        : "transparent"

                Behavior on color { ColorAnimation { duration: 140 } }

                Label {
                    anchors.centerIn: parent
                    width: parent.width - 8
                    horizontalAlignment: Text.AlignHCenter
                    elide: Text.ElideRight
                    text: segment.modelData
                    font.pixelSize: 12
                    font.weight: segment.active ? Font.DemiBold : Font.Medium
                    color: segment.active ? theme.accentForeground : theme.foreground
                    opacity: segment.active ? 1.0 : 0.78
                }

                HoverHandler {
                    id: segHover
                    cursorShape: Qt.PointingHandCursor
                }
                TapHandler {
                    onTapped: {
                        control.currentIndex = segment.index
                        control.picked(segment.index)
                    }
                }
            }
        }
    }
}
