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
    readonly property color hairline: Qt.rgba(theme.foreground.r, theme.foreground.g, theme.foreground.b, theme.light ? 0.12 : 0.11)
    readonly property color mutedText: theme.colors.muted || Qt.rgba(theme.foreground.r, theme.foreground.g, theme.foreground.b, 0.58)

    function indexForId(list, id) {
        for (let i = 0; i < list.length; ++i) {
            if (list[i].id === id)
                return i
        }
        return 0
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
        implicitWidth: 440
        spacing: 14
        LayoutMirroring.enabled: root.rightToLeft
        LayoutMirroring.childrenInherit: true

        RowLayout {
            Layout.fillWidth: true
            spacing: 10
            AppIcon {
                Layout.preferredWidth: 18
                Layout.preferredHeight: 18
                name: "settings"
                color: theme.accent
            }
            Label {
                text: qsTr("Audio & Video Devices")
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

        ColumnLayout {
            Layout.fillWidth: true
            spacing: 5
            Label {
                text: qsTr("Microphone")
                font.pixelSize: 12
                font.weight: Font.Medium
                color: root.mutedText
            }
            ComboBox {
                Layout.fillWidth: true
                implicitHeight: 38
                enabled: backend.audioInputDevices.length > 0
                model: backend.audioInputDevices.length > 0
                    ? backend.audioInputDevices
                    : [{ id: "", name: qsTr("No devices detected") }]
                textRole: "name"
                currentIndex: root.indexForId(backend.audioInputDevices, backend.selectedAudioInput)
                Material.roundedScale: theme.radius
                onActivated: idx => {
                    if (idx >= 0 && idx < backend.audioInputDevices.length)
                        backend.setAudioInput(backend.audioInputDevices[idx].id)
                }
            }
        }

        ColumnLayout {
            Layout.fillWidth: true
            spacing: 5
            Label {
                text: qsTr("Speaker / Headset")
                font.pixelSize: 12
                font.weight: Font.Medium
                color: root.mutedText
            }
            ComboBox {
                Layout.fillWidth: true
                implicitHeight: 38
                enabled: backend.audioOutputDevices.length > 0
                model: backend.audioOutputDevices.length > 0
                    ? backend.audioOutputDevices
                    : [{ id: "", name: qsTr("No devices detected") }]
                textRole: "name"
                currentIndex: root.indexForId(backend.audioOutputDevices, backend.selectedAudioOutput)
                Material.roundedScale: theme.radius
                onActivated: idx => {
                    if (idx >= 0 && idx < backend.audioOutputDevices.length)
                        backend.setAudioOutput(backend.audioOutputDevices[idx].id)
                }
            }
        }

        ColumnLayout {
            Layout.fillWidth: true
            spacing: 5
            Label {
                text: qsTr("Camera")
                font.pixelSize: 12
                font.weight: Font.Medium
                color: root.mutedText
            }
            ComboBox {
                Layout.fillWidth: true
                implicitHeight: 38
                enabled: backend.videoCaptureDevices.length > 0
                model: backend.videoCaptureDevices.length > 0
                    ? backend.videoCaptureDevices
                    : [{ id: "", name: qsTr("No devices detected") }]
                textRole: "name"
                currentIndex: root.indexForId(backend.videoCaptureDevices, backend.selectedVideoDevice)
                Material.roundedScale: theme.radius
                onActivated: idx => {
                    if (idx >= 0 && idx < backend.videoCaptureDevices.length)
                        backend.setVideoDevice(backend.videoCaptureDevices[idx].id)
                }
            }
        }

        Rectangle {
            Layout.fillWidth: true
            Layout.preferredHeight: 1
            color: root.hairline
        }

        RowLayout {
            Layout.fillWidth: true
            spacing: 10
            Label {
                text: qsTr("SIP engine: %1").arg(backend.engineName)
                font.pixelSize: 12
                color: root.mutedText
                Layout.fillWidth: true
                elide: Text.ElideRight
            }
            AppButton {
                text: qsTr("Refresh")
                implicitHeight: 36
                onClicked: backend.refreshDevices()
            }
        }
    }
}
