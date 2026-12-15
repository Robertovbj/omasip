import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

// Custom dropdown select matching AppTextField's Omarchy geometry: explicit
// label above, crisp 38px trigger with vector chevron, and a cleanly anchored
// popup list below the trigger (never overlapping it like Material ComboBox).
ColumnLayout {
    id: root

    property string label: ""
    // Each entry can be a plain string or an object { id/value, name/label }.
    property var options: []
    property int currentIndex: 0
    property string textRole: "name"
    property string emptyText: ""
    property bool controlEnabled: true
    property alias focusTarget: trigger
    property Item navUp: null
    property Item navDown: null

    signal activated(int index)

    readonly property bool interactive: controlEnabled && options.length > 0
    readonly property color hairline: Qt.rgba(theme.foreground.r, theme.foreground.g, theme.foreground.b, theme.light ? 0.14 : 0.13)
    readonly property color mutedText: theme.colors.muted || Qt.rgba(theme.foreground.r, theme.foreground.g, theme.foreground.b, 0.58)

    function labelFor(item) {
        if (item === undefined || item === null)
            return ""
        if (typeof item === "string")
            return item
        if (item[textRole] !== undefined)
            return String(item[textRole])
        if (item.label !== undefined)
            return String(item.label)
        return ""
    }

    readonly property string displayText: {
        if (!options || options.length === 0)
            return emptyText
        const idx = Math.max(0, Math.min(currentIndex, options.length - 1))
        return labelFor(options[idx])
    }

    spacing: 5

    Label {
        visible: root.label !== ""
        text: root.label
        font.pixelSize: 12
        font.weight: Font.Medium
        color: root.mutedText
        elide: Text.ElideRight
        Layout.fillWidth: true
    }

    AbstractButton {
        id: trigger
        Layout.fillWidth: true
        Layout.preferredHeight: 38
        enabled: root.interactive
        padding: 0
        topInset: 0
        bottomInset: 0
        leftInset: 0
        rightInset: 0
        hoverEnabled: true
        focusPolicy: Qt.TabFocus
        KeyNavigation.up: root.navUp
        KeyNavigation.down: root.navDown
        Keys.onReturnPressed: event => {
            if (root.interactive) {
                dropdown.open()
                event.accepted = true
            }
        }
        Keys.onEnterPressed: event => {
            if (root.interactive) {
                dropdown.open()
                event.accepted = true
            }
        }

        onClicked: {
            if (dropdown.opened)
                dropdown.close()
            else
                dropdown.open()
        }

        HoverHandler {
            cursorShape: root.interactive ? Qt.PointingHandCursor : Qt.ArrowCursor
        }

        contentItem: RowLayout {
            anchors.fill: parent
            anchors.leftMargin: 11
            anchors.rightMargin: 10
            spacing: 8

            Label {
                Layout.fillWidth: true
                text: root.displayText
                font.pixelSize: 13
                color: root.interactive ? theme.foreground : root.mutedText
                opacity: root.interactive ? 1.0 : 0.7
                elide: Text.ElideRight
                verticalAlignment: Text.AlignVCenter
            }

            AppIcon {
                Layout.preferredWidth: 14
                Layout.preferredHeight: 14
                name: "chevron-down"
                color: dropdown.opened ? theme.accent : root.mutedText
                opacity: root.interactive ? 1.0 : 0.45
            }
        }

        background: Rectangle {
            radius: Math.min(6, theme.radius + 2)
            color: !root.interactive
                ? Qt.rgba(theme.foreground.r, theme.foreground.g, theme.foreground.b, 0.025)
                : trigger.down || dropdown.opened
                    ? Qt.rgba(theme.foreground.r, theme.foreground.g, theme.foreground.b, 0.14)
                    : trigger.hovered
                        ? Qt.rgba(theme.foreground.r, theme.foreground.g, theme.foreground.b, 0.10)
                        : Qt.rgba(theme.foreground.r, theme.foreground.g, theme.foreground.b, theme.light ? 0.035 : 0.05)
            border.color: dropdown.opened || trigger.visualFocus ? theme.accent : root.hairline
            border.width: dropdown.opened || trigger.visualFocus ? 1.5 : 1

            Behavior on color { ColorAnimation { duration: 120 } }
        }

        Popup {
            id: dropdown
            y: trigger.height + 4
            width: trigger.width
            padding: 4
            focus: true
            closePolicy: Popup.CloseOnEscape | Popup.CloseOnPressOutsideParent

            property int highlightedIndex: 0

            onOpened: {
                highlightedIndex = Math.max(0, Math.min(root.currentIndex, Math.max(0, root.options.length - 1)))
                optionList.forceActiveFocus()
            }

            background: Rectangle {
                color: theme.background
                border.color: Qt.rgba(theme.foreground.r, theme.foreground.g, theme.foreground.b, 0.18)
                border.width: 1
                radius: Math.min(8, theme.radius + 3)
            }

            contentItem: ListView {
                id: optionList
                implicitWidth: dropdown.width - 8
                implicitHeight: Math.min(240, contentHeight)
                clip: true
                spacing: 2
                focus: true
                model: root.options

                Keys.onUpPressed: event => {
                    if (root.options.length > 0) {
                        dropdown.highlightedIndex = (dropdown.highlightedIndex - 1 + root.options.length) % root.options.length
                        positionViewAtIndex(dropdown.highlightedIndex, ListView.Contain)
                        event.accepted = true
                    }
                }
                Keys.onDownPressed: event => {
                    if (root.options.length > 0) {
                        dropdown.highlightedIndex = (dropdown.highlightedIndex + 1) % root.options.length
                        positionViewAtIndex(dropdown.highlightedIndex, ListView.Contain)
                        event.accepted = true
                    }
                }
                Keys.onReturnPressed: event => {
                    if (dropdown.highlightedIndex >= 0 && dropdown.highlightedIndex < root.options.length) {
                        root.currentIndex = dropdown.highlightedIndex
                        root.activated(dropdown.highlightedIndex)
                        dropdown.close()
                        event.accepted = true
                    }
                }
                Keys.onEnterPressed: event => {
                    if (dropdown.highlightedIndex >= 0 && dropdown.highlightedIndex < root.options.length) {
                        root.currentIndex = dropdown.highlightedIndex
                        root.activated(dropdown.highlightedIndex)
                        dropdown.close()
                        event.accepted = true
                    }
                }
                Keys.onSpacePressed: event => {
                    if (dropdown.highlightedIndex >= 0 && dropdown.highlightedIndex < root.options.length) {
                        root.currentIndex = dropdown.highlightedIndex
                        root.activated(dropdown.highlightedIndex)
                        dropdown.close()
                        event.accepted = true
                    }
                }

                delegate: AbstractButton {
                    id: optBtn
                    required property int index
                    required property var modelData
                    readonly property bool selected: index === root.currentIndex
                    readonly property bool highlighted: index === dropdown.highlightedIndex

                    width: optionList.width
                    height: 34
                    padding: 0
                    topInset: 0
                    bottomInset: 0
                    leftInset: 0
                    rightInset: 0
                    hoverEnabled: true

                    HoverHandler {
                        cursorShape: Qt.PointingHandCursor
                        onHoveredChanged: if (hovered) dropdown.highlightedIndex = optBtn.index
                    }

                    onClicked: {
                        root.currentIndex = index
                        root.activated(index)
                        dropdown.close()
                    }

                    contentItem: RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 10
                        anchors.rightMargin: 10
                        spacing: 8

                        Label {
                            Layout.fillWidth: true
                            text: root.labelFor(optBtn.modelData)
                            font.pixelSize: 13
                            font.weight: optBtn.selected ? Font.DemiBold : Font.Normal
                            color: optBtn.selected ? theme.accent : theme.foreground
                            elide: Text.ElideRight
                            verticalAlignment: Text.AlignVCenter
                        }

                        AppIcon {
                            visible: optBtn.selected
                            Layout.preferredWidth: 14
                            Layout.preferredHeight: 14
                            name: "check"
                            color: theme.accent
                        }
                    }

                    background: Rectangle {
                        radius: Math.min(4, theme.radius + 1)
                        color: optBtn.down
                            ? Qt.rgba(theme.foreground.r, theme.foreground.g, theme.foreground.b, 0.16)
                            : (optBtn.hovered || optBtn.highlighted)
                                ? Qt.rgba(theme.foreground.r, theme.foreground.g, theme.foreground.b, 0.12)
                                : optBtn.selected
                                    ? Qt.rgba(theme.accent.r, theme.accent.g, theme.accent.b, 0.10)
                                    : "transparent"
                        border.color: optBtn.highlighted ? theme.accent : "transparent"
                        border.width: optBtn.highlighted ? 1 : 0

                        Behavior on color { ColorAnimation { duration: 100 } }
                    }
                }
            }
        }
    }
}
