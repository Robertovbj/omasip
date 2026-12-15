import QtQuick
import QtQuick.Controls
import QtQuick.Controls.Material
import QtQuick.Layouts

Popup {
    id: root
    anchors.centerIn: Overlay.overlay
    modal: true
    focus: true
    padding: 24
    closePolicy: Popup.CloseOnEscape | Popup.CloseOnPressOutside

    Material.theme: theme.light ? Material.Light : Material.Dark
    Material.accent: theme.accent
    Material.background: theme.background
    Material.foreground: theme.foreground

    readonly property bool rightToLeft: Qt.application.layoutDirection === Qt.RightToLeft

    background: Rectangle {
        color: theme.background
        border.color: theme.colors.muted || theme.foreground
        border.width: 1
        radius: theme.radius
    }

    contentItem: ColumnLayout {
        implicitWidth: 420
        spacing: 12
        LayoutMirroring.enabled: root.rightToLeft
        LayoutMirroring.childrenInherit: true

        RowLayout {
            Layout.fillWidth: true
            Label {
                text: qsTr("Keyboard shortcuts")
                font.pixelSize: 18
                font.bold: true
                Layout.fillWidth: true
            }
            ToolButton {
                text: "×"
                Material.roundedScale: theme.radius
                onClicked: root.close()
            }
        }

        GridLayout {
            Layout.fillWidth: true
            columns: 2
            columnSpacing: 16
            rowSpacing: 8

            Repeater {
                model: [
                    { key: "?", label: qsTr("Show keyboard shortcuts") },
                    { key: "Ctrl+K", label: qsTr("Focus search") },
                    { key: "1 / 2 / 3", label: qsTr("Switch Recents, Contacts, Messages") },
                    { key: "Ctrl+N", label: qsTr("New contact") },
                    { key: "Ctrl+A", label: qsTr("Manage SIP accounts") },
                    { key: "Ctrl+,", label: qsTr("Audio and video devices") },
                    { key: "A", label: qsTr("Answer incoming call") },
                    { key: "M", label: qsTr("Mute or unmute microphone") },
                    { key: "H", label: qsTr("Hold or resume call") },
                    { key: "V", label: qsTr("Toggle video") },
                    { key: "T", label: qsTr("Transfer active call") },
                    { key: "Esc", label: qsTr("Hang up or close dialog") },
                    { key: "Ctrl+Q", label: qsTr("Quit Omasip") }
                ]
                delegate: RowLayout {
                    required property var modelData
                    Layout.columnSpan: 2
                    Layout.fillWidth: true
                    spacing: 12

                    Label {
                        text: modelData.label
                        Layout.fillWidth: true
                        elide: Text.ElideRight
                    }
                    Rectangle {
                        color: theme.colors.selection || theme.background
                        radius: Math.min(4, theme.radius)
                        implicitWidth: keyLabel.implicitWidth + 14
                        implicitHeight: keyLabel.implicitHeight + 6

                        Label {
                            id: keyLabel
                            anchors.centerIn: parent
                            text: modelData.key
                            font.family: "monospace"
                            font.pixelSize: 12
                        }
                    }
                }
            }
        }
    }
}
