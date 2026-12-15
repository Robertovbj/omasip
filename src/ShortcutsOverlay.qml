import QtQuick
import QtQuick.Controls
import QtQuick.Controls.Material
import QtQuick.Layouts

Popup {
    id: root
    anchors.centerIn: Overlay.overlay
    width: Math.min(460, Overlay.overlay ? Overlay.overlay.width - 24 : 460)
    modal: true
    focus: true
    padding: width < 400 ? 16 : 24
    closePolicy: Popup.CloseOnEscape | Popup.CloseOnPressOutside

    Material.theme: theme.light ? Material.Light : Material.Dark
    Material.accent: theme.accent
    Material.background: theme.background
    Material.foreground: theme.foreground

    readonly property bool rightToLeft: Qt.application.layoutDirection === Qt.RightToLeft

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
        implicitWidth: 420
        spacing: 12
        LayoutMirroring.enabled: root.rightToLeft
        LayoutMirroring.childrenInherit: true

        RowLayout {
            Layout.fillWidth: true
            spacing: 8
            AppIcon {
                Layout.preferredWidth: 18
                Layout.preferredHeight: 18
                name: "keyboard"
                color: theme.accent
            }
            Label {
                text: qsTr("Keyboard shortcuts")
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
            color: Qt.rgba(theme.foreground.r, theme.foreground.g, theme.foreground.b, 0.10)
        }

        GridLayout {
            Layout.fillWidth: true
            columns: 2
            columnSpacing: 16
            rowSpacing: 8

            Repeater {
                model: [
                    { key: "?", label: qsTr("Show keyboard shortcuts") },
                    { key: "F", label: qsTr("Click any control (Vimium hints)") },
                    { key: "0-9 * #", label: qsTr("Dial digits or send DTMF") },
                    { key: "Ctrl+K", label: qsTr("Focus search") },
                    { key: "Alt+1 / 2 / 3", label: qsTr("Switch Recents, Contacts, Messages") },
                    { key: "Ctrl+N", label: qsTr("New contact") },
                    { key: "Ctrl+A", label: qsTr("Manage SIP accounts") },
                    { key: "Ctrl+O", label: qsTr("Audio, video and codecs") },
                    { key: "A", label: qsTr("Answer incoming call") },
                    { key: "D", label: qsTr("Decline incoming call") },
                    { key: "M", label: qsTr("Mute in call, or message from dialpad") },
                    { key: "P", label: qsTr("Pause or resume call") },
                    { key: "V", label: qsTr("Toggle video, or video call from dialpad") },
                    { key: "K", label: qsTr("Show or hide in-call keypad") },
                    { key: "T", label: qsTr("Transfer active call") },
                    { key: "Esc", label: qsTr("Leave input or close dialog") },
                    { key: "Ctrl+Q", label: qsTr("Quit Omasip") }
                ]
                delegate: RowLayout {
                    required property var modelData
                    Layout.columnSpan: 2
                    Layout.fillWidth: true
                    spacing: 12

                    Label {
                        text: modelData.label
                        font.pixelSize: 13
                        Layout.fillWidth: true
                        elide: Text.ElideRight
                    }
                    Rectangle {
                        color: Qt.rgba(theme.foreground.r, theme.foreground.g, theme.foreground.b, 0.08)
                        border.color: Qt.rgba(theme.foreground.r, theme.foreground.g, theme.foreground.b, 0.14)
                        border.width: 1
                        radius: Math.min(4, theme.radius + 1)
                        implicitWidth: keyLabel.implicitWidth + 14
                        implicitHeight: keyLabel.implicitHeight + 6

                        Label {
                            id: keyLabel
                            anchors.centerIn: parent
                            text: modelData.key
                            font.family: "monospace"
                            font.pixelSize: 11
                            font.weight: Font.Medium
                        }
                    }
                }
            }
        }
    }
}
