import QtQuick
import QtQuick.Controls
import QtQuick.Controls.Material
import QtQuick.Layouts

Dialog {
    id: root
    anchors.centerIn: Overlay.overlay
    modal: true
    focus: true
    title: qsTr("Audio & Video Devices")
    standardButtons: Dialog.Close

    Material.theme: theme.light ? Material.Light : Material.Dark
    Material.accent: theme.accent
    Material.background: theme.background
    Material.foreground: theme.foreground

    readonly property bool rightToLeft: Qt.application.layoutDirection === Qt.RightToLeft

    function indexForId(list, id) {
        for (let i = 0; i < list.length; ++i) {
            if (list[i].id === id)
                return i
        }
        return 0
    }

    background: Rectangle {
        color: theme.background
        border.color: theme.colors.muted || theme.foreground
        border.width: 1
        radius: theme.radius
    }

    contentItem: Item {
        implicitWidth: 440
        implicitHeight: prefsCol.implicitHeight
        LayoutMirroring.enabled: root.rightToLeft
        LayoutMirroring.childrenInherit: true

        ColumnLayout {
            id: prefsCol
            anchors.left: parent.left
            anchors.right: parent.right
            spacing: 12

            Label {
                text: qsTr("Microphone")
                font.bold: true
            }
            ComboBox {
                Layout.fillWidth: true
                model: backend.audioInputDevices
                textRole: "name"
                currentIndex: root.indexForId(backend.audioInputDevices, backend.selectedAudioInput)
                Material.roundedScale: theme.radius
                onActivated: idx => {
                    if (idx >= 0 && idx < backend.audioInputDevices.length)
                        backend.setAudioInput(backend.audioInputDevices[idx].id)
                }
            }

            Label {
                text: qsTr("Speaker / Headset")
                font.bold: true
            }
            ComboBox {
                Layout.fillWidth: true
                model: backend.audioOutputDevices
                textRole: "name"
                currentIndex: root.indexForId(backend.audioOutputDevices, backend.selectedAudioOutput)
                Material.roundedScale: theme.radius
                onActivated: idx => {
                    if (idx >= 0 && idx < backend.audioOutputDevices.length)
                        backend.setAudioOutput(backend.audioOutputDevices[idx].id)
                }
            }

            Label {
                text: qsTr("Camera")
                font.bold: true
            }
            ComboBox {
                Layout.fillWidth: true
                model: backend.videoCaptureDevices
                textRole: "name"
                currentIndex: root.indexForId(backend.videoCaptureDevices, backend.selectedVideoDevice)
                Material.roundedScale: theme.radius
                onActivated: idx => {
                    if (idx >= 0 && idx < backend.videoCaptureDevices.length)
                        backend.setVideoDevice(backend.videoCaptureDevices[idx].id)
                }
            }

            RowLayout {
                Layout.fillWidth: true
                spacing: 10
                Label {
                    text: qsTr("SIP engine: %1").arg(backend.engineName)
                    color: theme.colors.muted || theme.foreground
                    Layout.fillWidth: true
                    elide: Text.ElideRight
                }
                Button {
                    text: qsTr("Refresh")
                    flat: true
                    Material.roundedScale: theme.radius
                    onClicked: backend.refreshDevices()
                }
            }
        }
    }
}
