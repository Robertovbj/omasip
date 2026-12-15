import QtQuick
import QtQuick.Controls
import QtQuick.Controls.Material
import QtQuick.Layouts

Popup {
    id: root
    anchors.centerIn: Overlay.overlay
    width: Math.min(540, Overlay.overlay ? Overlay.overlay.width - 24 : 540)
    modal: true
    focus: true
    padding: width < 420 ? 16 : 24
    closePolicy: Popup.CloseOnEscape | Popup.CloseOnPressOutside

    Material.theme: theme.light ? Material.Light : Material.Dark
    Material.accent: theme.accent
    Material.background: theme.background
    Material.foreground: theme.foreground

    readonly property bool rightToLeft: Qt.application.layoutDirection === Qt.RightToLeft
    readonly property color hairline: Qt.rgba(theme.foreground.r, theme.foreground.g, theme.foreground.b, theme.light ? 0.12 : 0.11)
    readonly property color mutedText: theme.colors.muted || Qt.rgba(theme.foreground.r, theme.foreground.g, theme.foreground.b, 0.58)
    // 0 = Devices, 1 = Codecs, 2 = SIP Log
    property int currentTab: 0

    function syncMicMonitor() {
        if (root.opened && root.currentTab === 0)
            backend.startMicMonitor()
        else
            backend.stopMicMonitor()
    }

    onOpened: {
        prefsTabs.forceActiveFocus()
        syncMicMonitor()
    }
    onClosed: backend.stopMicMonitor()
    onCurrentTabChanged: syncMicMonitor()

    Shortcut { sequence: "Alt+1"; enabled: root.opened; onActivated: root.currentTab = 0 }
    Shortcut { sequence: "Alt+2"; enabled: root.opened; onActivated: root.currentTab = 1 }
    Shortcut { sequence: "Alt+3"; enabled: root.opened; onActivated: root.currentTab = 2 }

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
        spacing: 14
        LayoutMirroring.enabled: root.rightToLeft
        LayoutMirroring.childrenInherit: true

        RowLayout {
            Layout.fillWidth: true
            spacing: 10
            AppIcon {
                Layout.preferredWidth: 18
                Layout.preferredHeight: 18
                name: "sliders"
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

        AppSegmented {
            id: prefsTabs
            Layout.fillWidth: true
            options: [qsTr("Devices"), qsTr("Codecs"), qsTr("SIP Log")]
            currentIndex: root.currentTab
            onPicked: idx => root.currentTab = idx
            KeyNavigation.down: root.currentTab === 0
                ? (micSelect.interactive ? micSelect.focusTarget
                   : speakerSelect.interactive ? speakerSelect.focusTarget
                   : cameraSelect.interactive ? cameraSelect.focusTarget
                   : closeActionSelect.focusTarget)
                : (root.currentTab === 1 ? codecList : null)
        }

        StackLayout {
            Layout.fillWidth: true
            Layout.preferredHeight: Math.min(420, Overlay.overlay ? Overlay.overlay.height - 190 : 420)
            currentIndex: root.currentTab

            // Tab 0: Audio & Video Devices, live mic meter, speaker test, volumes, noise suppression
            Item {
                Flickable {
                    anchors.fill: parent
                    clip: true
                    contentWidth: width
                    contentHeight: devicesCol.implicitHeight
                    boundsBehavior: Flickable.StopAtBounds
                    ScrollBar.vertical: ScrollBar { policy: ScrollBar.AsNeeded }

                    ColumnLayout {
                        id: devicesCol
                        width: parent.width - 6
                        spacing: 12

                        // Microphone selector + Google Meet-style 3-bar live voice indicator
                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 10

                            AppSelect {
                                id: micSelect
                                Layout.fillWidth: true
                                label: qsTr("Microphone")
                                options: backend.audioInputDevices
                                textRole: "name"
                                emptyText: qsTr("No devices detected")
                                currentIndex: root.indexForId(backend.audioInputDevices, backend.selectedAudioInput)
                                navUp: prefsTabs
                                navDown: speakerSelect.interactive ? speakerSelect.focusTarget
                                       : cameraSelect.interactive ? cameraSelect.focusTarget
                                       : closeActionSelect.focusTarget
                                onActivated: idx => {
                                    if (idx >= 0 && idx < backend.audioInputDevices.length)
                                        backend.setAudioInput(backend.audioInputDevices[idx].id)
                                }
                            }

                            // Circular 3-bar live microphone level indicator
                            Rectangle {
                                objectName: "micLevelIndicator"
                                Layout.alignment: Qt.AlignBottom
                                Layout.preferredWidth: 38
                                Layout.preferredHeight: 38
                                radius: 19
                                color: backend.micLevel > 0.04
                                    ? theme.accent
                                    : Qt.rgba(theme.foreground.r, theme.foreground.g, theme.foreground.b, 0.12)

                                Behavior on color { ColorAnimation { duration: 120 } }

                                Row {
                                    anchors.centerIn: parent
                                    spacing: 3

                                    Repeater {
                                        model: [0.65, 1.0, 0.72]
                                        delegate: Rectangle {
                                            required property double modelData
                                            readonly property double level: Math.min(1.0, backend.micLevel * modelData)
                                            width: 4
                                            height: Math.max(4, Math.round(4 + level * 16))
                                            radius: 2
                                            anchors.verticalCenter: parent.verticalCenter
                                            color: backend.micLevel > 0.04 ? theme.accentForeground : root.mutedText

                                            Behavior on height { NumberAnimation { duration: 60 } }
                                        }
                                    }
                                }
                            }
                        }

                        // Input volume slider
                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 2
                            RowLayout {
                                Layout.fillWidth: true
                                Label {
                                    text: qsTr("Input volume")
                                    font.pixelSize: 12
                                    color: root.mutedText
                                    Layout.fillWidth: true
                                }
                                Label {
                                    text: Math.round(backend.inputVolume * 100) + "%"
                                    font.family: "monospace"
                                    font.pixelSize: 11
                                    color: root.mutedText
                                }
                            }
                            Slider {
                                Layout.fillWidth: true
                                from: 0.0
                                to: 1.5
                                stepSize: 0.05
                                value: backend.inputVolume
                                onMoved: backend.inputVolume = value
                            }
                        }

                        // Noise suppression slider
                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 2
                            RowLayout {
                                Layout.fillWidth: true
                                Label {
                                    text: qsTr("Noise suppression")
                                    font.pixelSize: 12
                                    color: root.mutedText
                                    Layout.fillWidth: true
                                }
                                Label {
                                    text: backend.noiseSuppression === 0 ? qsTr("Off") : backend.noiseSuppression + "%"
                                    font.family: "monospace"
                                    font.pixelSize: 11
                                    color: root.mutedText
                                }
                            }
                            Slider {
                                Layout.fillWidth: true
                                from: 0
                                to: 100
                                stepSize: 5
                                value: backend.noiseSuppression
                                onMoved: backend.noiseSuppression = Math.round(value)
                            }
                        }

                        // Speaker / Headset selector + Google Meet-style "Test" button
                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 10

                            AppSelect {
                                id: speakerSelect
                                Layout.fillWidth: true
                                label: qsTr("Speaker / Headset")
                                options: backend.audioOutputDevices
                                textRole: "name"
                                emptyText: qsTr("No devices detected")
                                currentIndex: root.indexForId(backend.audioOutputDevices, backend.selectedAudioOutput)
                                navUp: micSelect.interactive ? micSelect.focusTarget : prefsTabs
                                navDown: cameraSelect.interactive ? cameraSelect.focusTarget : closeActionSelect.focusTarget
                                onActivated: idx => {
                                    if (idx >= 0 && idx < backend.audioOutputDevices.length)
                                        backend.setAudioOutput(backend.audioOutputDevices[idx].id)
                                }
                            }

                            AppButton {
                                objectName: "testSpeakerButton"
                                Layout.alignment: Qt.AlignBottom
                                implicitHeight: 38
                                ghost: true
                                enabled: backend.audioOutputDevices.length > 0 && !backend.speakerTesting
                                text: backend.speakerTesting ? qsTr("Testing…") : qsTr("Test")
                                onClicked: backend.testSpeaker()
                            }
                        }

                        // Output volume slider
                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 2
                            RowLayout {
                                Layout.fillWidth: true
                                Label {
                                    text: qsTr("Output volume")
                                    font.pixelSize: 12
                                    color: root.mutedText
                                    Layout.fillWidth: true
                                }
                                Label {
                                    text: Math.round(backend.outputVolume * 100) + "%"
                                    font.family: "monospace"
                                    font.pixelSize: 11
                                    color: root.mutedText
                                }
                            }
                            Slider {
                                Layout.fillWidth: true
                                from: 0.0
                                to: 1.5
                                stepSize: 0.05
                                value: backend.outputVolume
                                onMoved: backend.outputVolume = value
                            }
                        }

                        // Ringtone volume slider
                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 2
                            RowLayout {
                                Layout.fillWidth: true
                                Label {
                                    text: qsTr("Ringtone volume")
                                    font.pixelSize: 12
                                    color: root.mutedText
                                    Layout.fillWidth: true
                                }
                                Label {
                                    text: Math.round(backend.ringtoneVolume * 100) + "%"
                                    font.family: "monospace"
                                    font.pixelSize: 11
                                    color: root.mutedText
                                }
                            }
                            Slider {
                                Layout.fillWidth: true
                                from: 0.0
                                to: 1.0
                                stepSize: 0.05
                                value: backend.ringtoneVolume
                                onMoved: backend.ringtoneVolume = value
                            }
                        }

                        AppSelect {
                            id: cameraSelect
                            Layout.fillWidth: true
                            label: qsTr("Camera")
                            options: backend.videoCaptureDevices
                            textRole: "name"
                            emptyText: qsTr("No devices detected")
                            currentIndex: root.indexForId(backend.videoCaptureDevices, backend.selectedVideoDevice)
                            navUp: speakerSelect.interactive ? speakerSelect.focusTarget
                                 : micSelect.interactive ? micSelect.focusTarget
                                 : prefsTabs
                            navDown: closeActionSelect.focusTarget
                            onActivated: idx => {
                                if (idx >= 0 && idx < backend.videoCaptureDevices.length)
                                    backend.setVideoDevice(backend.videoCaptureDevices[idx].id)
                            }
                        }

                        AppSelect {
                            id: closeActionSelect
                            objectName: "closeActionSelect"
                            Layout.fillWidth: true
                            label: qsTr("When closing the window")
                            options: [
                                { id: "tray", name: qsTr("Keep running in tray") },
                                { id: "minimize", name: qsTr("Minimize window") },
                                { id: "quit", name: qsTr("Quit Omasip") }
                            ]
                            textRole: "name"
                            currentIndex: Math.max(0, ["tray", "minimize", "quit"].indexOf(backend.closeAction))
                            navUp: cameraSelect.interactive ? cameraSelect.focusTarget
                                 : speakerSelect.interactive ? speakerSelect.focusTarget
                                 : micSelect.interactive ? micSelect.focusTarget
                                 : prefsTabs
                            navDown: refreshBtn
                            onActivated: idx => {
                                const actions = ["tray", "minimize", "quit"]
                                if (idx >= 0 && idx < actions.length)
                                    backend.closeAction = actions[idx]
                            }
                        }
                    }
                }
            }

            // Tab 1: Audio Codecs (enable/disable + reorder priority)
            Item {
                ColumnLayout {
                    anchors.fill: parent
                    spacing: 8

                    Label {
                        text: qsTr("Enable and order preferred audio codecs (top has highest priority).")
                        font.pixelSize: 12
                        color: root.mutedText
                        wrapMode: Text.Wrap
                        Layout.fillWidth: true
                    }

                    ListView {
                        id: codecList
                        objectName: "codecList"
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        clip: true
                        spacing: 4
                        activeFocusOnTab: true
                        keyNavigationEnabled: true
                        model: backend.audioCodecs

                        Keys.onUpPressed: event => {
                            if (currentIndex > 0) {
                                decrementCurrentIndex()
                                event.accepted = true
                            } else {
                                prefsTabs.forceActiveFocus()
                                event.accepted = true
                            }
                        }
                        Keys.onDownPressed: event => {
                            if (currentIndex < count - 1) {
                                incrementCurrentIndex()
                                event.accepted = true
                            }
                        }
                        Keys.onSpacePressed: event => {
                            if (currentIndex >= 0 && currentIndex < backend.audioCodecs.length) {
                                const c = backend.audioCodecs[currentIndex]
                                backend.toggleCodec(c.id, !c.enabled)
                                event.accepted = true
                            }
                        }
                        Keys.onReturnPressed: event => {
                            if (currentIndex >= 0 && currentIndex < backend.audioCodecs.length) {
                                const c = backend.audioCodecs[currentIndex]
                                backend.toggleCodec(c.id, !c.enabled)
                                event.accepted = true
                            }
                        }

                        delegate: Rectangle {
                            required property int index
                            required property var modelData
                            width: ListView.view.width
                            height: 40
                            radius: Math.min(6, theme.radius + 2)
                            color: modelData.enabled
                                ? Qt.rgba(theme.foreground.r, theme.foreground.g, theme.foreground.b, 0.05)
                                : "transparent"
                            border.color: (codecList.activeFocus && ListView.isCurrentItem) ? theme.accent : root.hairline
                            border.width: (codecList.activeFocus && ListView.isCurrentItem) ? 1.5 : 1

                            RowLayout {
                                anchors.fill: parent
                                anchors.leftMargin: 6
                                anchors.rightMargin: 6
                                spacing: 6

                                CheckBox {
                                    checked: Boolean(modelData.enabled)
                                    onToggled: backend.toggleCodec(modelData.id, checked)
                                }

                                Label {
                                    Layout.fillWidth: true
                                    text: modelData.id
                                    font.family: "monospace"
                                    font.pixelSize: 13
                                    font.weight: modelData.enabled ? Font.DemiBold : Font.Normal
                                    opacity: modelData.enabled ? 1.0 : 0.55
                                    elide: Text.ElideRight
                                }

                                IconButton {
                                    iconName: "chevron-up"
                                    iconSize: 14
                                    implicitWidth: 28
                                    implicitHeight: 28
                                    enabled: index > 0
                                    tooltipText: qsTr("Move up")
                                    onClicked: backend.moveCodec(modelData.id, -1)
                                }
                                IconButton {
                                    iconName: "chevron-down"
                                    iconSize: 14
                                    implicitWidth: 28
                                    implicitHeight: 28
                                    enabled: index < backend.audioCodecs.length - 1
                                    tooltipText: qsTr("Move down")
                                    onClicked: backend.moveCodec(modelData.id, 1)
                                }
                            }
                        }

                        Label {
                            anchors.centerIn: parent
                            visible: codecList.count === 0
                            text: qsTr("No codecs available")
                            color: root.mutedText
                            font.pixelSize: 13
                        }
                    }
                }
            }

            // Tab 2: Live SIP Log
            Item {
                ColumnLayout {
                    anchors.fill: parent
                    spacing: 8

                    Rectangle {
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        radius: Math.min(6, theme.radius + 2)
                        color: Qt.rgba(theme.foreground.r, theme.foreground.g, theme.foreground.b, 0.04)
                        border.color: root.hairline
                        border.width: 1

                        ScrollView {
                            anchors.fill: parent
                            anchors.margins: 8
                            clip: true

                            TextArea {
                                readOnly: true
                                selectByMouse: true
                                wrapMode: TextEdit.WrapAnywhere
                                font.family: "monospace"
                                font.pixelSize: 11
                                color: theme.foreground
                                background: null
                                text: backend.sipLog !== "" ? backend.sipLog : qsTr("No SIP activity logged yet.")
                            }
                        }
                    }

                    RowLayout {
                        Layout.fillWidth: true
                        Item { Layout.fillWidth: true }
                        AppButton {
                            ghost: true
                            iconName: "trash"
                            implicitHeight: 34
                            text: qsTr("Clear")
                            onClicked: backend.clearSipLog()
                        }
                    }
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
                id: refreshBtn
                visible: root.currentTab === 0
                text: qsTr("Refresh")
                implicitHeight: 36
                KeyNavigation.up: closeActionSelect.focusTarget
                onClicked: backend.refreshDevices()
            }
        }
    }
}
