import QtQuick
import QtQuick.Controls

// Segmented tab switcher in Omarchy's minimal style: subtle outer capsule,
// crisp active pill, smooth hover state, and full keyboard accessibility.
Rectangle {
    id: control

    property var options: []
    property int currentIndex: 0

    signal picked(int index)

    function mixColor(base, ink, amount) {
        return Qt.rgba(
            base.r + (ink.r - base.r) * amount,
            base.g + (ink.g - base.g) * amount,
            base.b + (ink.b - base.b) * amount,
            1.0
        )
    }

    readonly property color selectionColor: theme.colors.selection || mixColor(theme.background, theme.accent, 0.30)
    readonly property color hoverColor: mixColor(theme.background, theme.accent, 0.22)
    readonly property color borderColor: mixColor(theme.background, theme.foreground, 0.22)
    readonly property color mutedColor: mixColor(theme.background, theme.foreground, 0.62)

    implicitHeight: 34
    radius: Math.min(4, theme.radius + 1)
    color: theme.background
    border.color: activeFocus ? theme.accent : borderColor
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
                radius: Math.min(3, theme.radius + 1)
                color: active
                    ? control.selectionColor
                    : segHover.hovered
                        ? control.hoverColor
                        : "transparent"

                Behavior on color { ColorAnimation { duration: 120 } }

                Label {
                    anchors.centerIn: parent
                    width: parent.width - 8
                    horizontalAlignment: Text.AlignHCenter
                    elide: Text.ElideRight
                    text: segment.modelData
                    font.pixelSize: 13
                    font.weight: segment.active ? Font.DemiBold : Font.Normal
                    color: segment.active ? theme.foreground : control.mutedColor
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
