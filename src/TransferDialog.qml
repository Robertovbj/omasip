import QtQuick
import QtQuick.Controls
import QtQuick.Controls.Material
import QtQuick.Layouts

Popup {
    id: root
    anchors.centerIn: Overlay.overlay
    width: Math.min(440, Overlay.overlay ? Overlay.overlay.width - 24 : 440)
    modal: true
    focus: true
    padding: width < 400 ? 16 : 24
    closePolicy: Popup.CloseOnEscape | Popup.CloseOnPressOutside

    Material.theme: theme.light ? Material.Light : Material.Dark
    Material.accent: theme.accent
    Material.background: theme.background
    Material.foreground: theme.foreground

    readonly property bool rightToLeft: Qt.application.layoutDirection === Qt.RightToLeft
    readonly property color hairline: Qt.rgba(theme.foreground.r, theme.foreground.g, theme.foreground.b, theme.light ? 0.12 : 0.11)
    readonly property color mutedText: theme.colors.muted || Qt.rgba(theme.foreground.r, theme.foreground.g, theme.foreground.b, 0.58)
    property bool attendedMode: false

    function openBlind() {
        attendedMode = false
        open()
    }

    function openAttended() {
        attendedMode = true
        open()
    }

    function executeTransfer(target) {
        if (target.trim() === "")
            return
        if (attendedMode)
            backend.startAttendedTransfer(target)
        else
            backend.blindTransfer(target)
        root.close()
    }

    readonly property var filteredContacts: {
        const needle = targetField.text.trim().toLowerCase()
        const all = backend.contacts || []
        if (needle === "")
            return all
        return all.filter(c =>
            (c.name || "").toLowerCase().includes(needle)
            || (c.uri || "").toLowerCase().includes(needle)
            || (c.extension || "").toLowerCase().includes(needle)
        )
    }

    onOpened: {
        targetField.text = ""
        targetField.forceInputFocus()
    }

    Overlay.modal: Rectangle {
        color: Qt.rgba(0, 0, 0, theme.light ? 0.35 : 0.62)
    }

    background: Rectangle {
        color: theme.background
        border.color: Qt.rgba(theme.foreground.r, theme.foreground.g, theme.foreground.b, 0.16)
        border.width: 1
        radius: Math.min(10, theme.radius + 4)
    }

    contentItem: ColumnLayout {
        spacing: 14
        LayoutMirroring.enabled: root.rightToLeft
        LayoutMirroring.childrenInherit: true

        RowLayout {
            Layout.fillWidth: true
            spacing: 10
            AppIcon {
                Layout.preferredWidth: 18
                Layout.preferredHeight: 18
                name: "transfer"
                color: theme.accent
            }
            Label {
                text: root.attendedMode ? qsTr("Attended Transfer") : qsTr("Direct Transfer")
                font.pixelSize: 17
                font.weight: Font.DemiBold
                Layout.fillWidth: true
            }
            IconButton {
                iconName: "close"
                iconSize: 15
                onClicked: root.close()
            }
        }

        Rectangle {
            Layout.fillWidth: true
            Layout.preferredHeight: 1
            color: root.hairline
        }

        AppTextField {
            id: targetField
            Layout.fillWidth: true
            label: qsTr("Extension or SIP URI")
            onAccepted: root.executeTransfer(text)
        }

        // Contacts quick-pick list filtered by what is typed above
        ListView {
            id: transferContactsList
            objectName: "transferContactsList"
            visible: backend.contacts.length > 0
            Layout.fillWidth: true
            Layout.preferredHeight: Math.min(200, Math.max(48, count * 50))
            clip: true
            spacing: 4
            model: root.filteredContacts

            delegate: AbstractButton {
                id: contactRow
                required property var modelData
                width: transferContactsList.width
                height: 46
                padding: 0
                topInset: 0
                bottomInset: 0
                leftInset: 0
                rightInset: 0
                hoverEnabled: true
                focusPolicy: Qt.TabFocus

                HoverHandler { cursorShape: Qt.PointingHandCursor }

                onClicked: root.executeTransfer(modelData.uri)

                contentItem: RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 10
                    anchors.rightMargin: 10
                    spacing: 10

                    AppIcon {
                        visible: Boolean(contactRow.modelData.favorite)
                        Layout.preferredWidth: 14
                        Layout.preferredHeight: 14
                        name: "star"
                        color: theme.accent
                    }

                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 1
                        Label {
                            text: contactRow.modelData.name
                            font.weight: Font.Medium
                            font.pixelSize: 13
                            elide: Text.ElideRight
                            Layout.fillWidth: true
                        }
                        Label {
                            text: contactRow.modelData.extension !== "" ? contactRow.modelData.extension : contactRow.modelData.uri
                            font.pixelSize: 11
                            color: root.mutedText
                            elide: Text.ElideRight
                            Layout.fillWidth: true
                        }
                    }

                    AppIcon {
                        Layout.preferredWidth: 15
                        Layout.preferredHeight: 15
                        name: "transfer"
                        color: root.mutedText
                    }
                }

                background: Rectangle {
                    radius: Math.min(6, theme.radius + 2)
                    color: contactRow.down
                        ? Qt.rgba(theme.foreground.r, theme.foreground.g, theme.foreground.b, 0.14)
                        : contactRow.hovered
                            ? Qt.rgba(theme.foreground.r, theme.foreground.g, theme.foreground.b, 0.08)
                            : Qt.rgba(theme.foreground.r, theme.foreground.g, theme.foreground.b, 0.03)
                    border.color: contactRow.visualFocus ? theme.accent : root.hairline
                    border.width: contactRow.visualFocus ? 1.5 : 1
                }
            }

            Label {
                anchors.centerIn: parent
                visible: transferContactsList.count === 0
                text: qsTr("No matching contacts")
                font.pixelSize: 12
                color: root.mutedText
            }
        }

        RowLayout {
            Layout.fillWidth: true
            Item { Layout.fillWidth: true }
            AppButton {
                primary: true
                iconName: root.attendedMode ? "phone" : "transfer"
                implicitHeight: 38
                enabled: targetField.text.trim() !== ""
                text: root.attendedMode ? qsTr("Call to consult") : qsTr("Transfer")
                onClicked: root.executeTransfer(targetField.text)
            }
        }
    }
}
