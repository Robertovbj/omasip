import QtQuick
import QtQuick.Controls
import QtQuick.Controls.Material
import QtQuick.Layouts

Popup {
    id: root
    anchors.centerIn: Overlay.overlay
    width: Math.min(580, Overlay.overlay ? Overlay.overlay.width - 24 : 580)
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
    // 0 = General, 1 = Devices, 2 = Codecs, 3 = SIP Log, 4 = About
    property int currentTab: 0

    function syncMicMonitor() {
        if (root.opened && root.currentTab === 1)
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
    Shortcut { sequence: "Alt+4"; enabled: root.opened; onActivated: root.currentTab = 3 }
    Shortcut { sequence: "Alt+5"; enabled: root.opened; onActivated: root.currentTab = 4 }

    function schemeOptions() {
        const list = theme.schemes
        const out = []
        for (let i = 0; i < list.length; ++i) {
            const item = list[i]
            let label = item.name
            if (item.id === "auto")
                label = qsTr("Automatic (Omarchy)")
            else if (item.id === "dark")
                label = qsTr("Dark")
            else if (item.id === "light")
                label = qsTr("Light")
            out.push({ id: item.id, name: label })
        }
        return out
    }

    function languageOptions() {
        const list = translator.languages
        const out = []
        for (let i = 0; i < list.length; ++i) {
            const item = list[i]
            out.push({
                id: item.id,
                name: item.id === "auto" ? qsTr("Automatic") : item.name
            })
        }
        return out
    }

    function aboutLink(url, text) {
        return url === "" ? text : "<a href=\"" + url + "\">" + text + "</a>"
    }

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
                text: qsTr("Options")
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
            options: [qsTr("General"), qsTr("Devices"), qsTr("Codecs"), qsTr("SIP Log"), qsTr("About")]
            currentIndex: root.currentTab
            onPicked: idx => root.currentTab = idx
            KeyNavigation.down: root.currentTab === 0
                ? themeSelect.focusTarget
                : root.currentTab === 1
                    ? (micSelect.interactive ? micSelect.focusTarget
                       : speakerSelect.interactive ? speakerSelect.focusTarget
                       : cameraSelect.interactive ? cameraSelect.focusTarget
                       : refreshBtn)
                    : (root.currentTab === 2 ? codecList : null)
        }

        StackLayout {
            Layout.fillWidth: true
            Layout.preferredHeight: Math.min(430, Overlay.overlay ? Overlay.overlay.height - 190 : 430)
            currentIndex: root.currentTab

            // Tab 0: General (Theme, Language, Close behavior, Notifications)
            Item {
                Flickable {
                    anchors.fill: parent
                    clip: true
                    contentWidth: width
                    contentHeight: generalCol.implicitHeight
                    boundsBehavior: Flickable.StopAtBounds
                    ScrollBar.vertical: ScrollBar { policy: ScrollBar.AsNeeded }

                    ColumnLayout {
                        id: generalCol
                        width: parent.width - 10
                        spacing: 14

                        AppSelect {
                            id: themeSelect
                            objectName: "themeSelect"
                            Layout.fillWidth: true
                            label: qsTr("Theme")
                            options: root.schemeOptions()
                            textRole: "name"
                            currentIndex: root.indexForId(options, theme.scheme)
                            navUp: prefsTabs
                            navDown: languageSelect.focusTarget
                            onActivated: idx => {
                                const opts = root.schemeOptions()
                                if (idx >= 0 && idx < opts.length)
                                    theme.scheme = opts[idx].id
                            }
                        }

                        AppSelect {
                            id: languageSelect
                            objectName: "languageSelect"
                            Layout.fillWidth: true
                            label: qsTr("Language")
                            options: root.languageOptions()
                            textRole: "name"
                            currentIndex: root.indexForId(options, translator.choice)
                            navUp: themeSelect.focusTarget
                            navDown: closeActionSelect.focusTarget
                            onActivated: idx => {
                                const opts = root.languageOptions()
                                if (idx >= 0 && idx < opts.length)
                                    translator.choice = opts[idx].id
                            }
                        }

                        AppSelect {
                            id: closeActionSelect
                            objectName: "closeActionSelect"
                            visible: Qt.platform.os !== "android"
                            Layout.fillWidth: true
                            label: qsTr("When closing the window")
                            options: [
                                { id: "tray", name: qsTr("Keep running in tray") },
                                { id: "minimize", name: qsTr("Minimize window") },
                                { id: "quit", name: qsTr("Quit Omasip") }
                            ]
                            textRole: "name"
                            currentIndex: Math.max(0, ["tray", "minimize", "quit"].indexOf(backend.closeAction))
                            navUp: languageSelect.focusTarget
                            navDown: notificationsCheck
                            onActivated: idx => {
                                const actions = ["tray", "minimize", "quit"]
                                if (idx >= 0 && idx < actions.length)
                                    backend.closeAction = actions[idx]
                            }
                        }

                        Rectangle {
                            Layout.fillWidth: true
                            Layout.preferredHeight: 1
                            color: root.hairline
                        }

                        Label {
                            text: qsTr("Notifications")
                            font.pixelSize: 12
                            font.weight: Font.Medium
                            color: root.mutedText
                            Layout.fillWidth: true
                        }

                        CheckBox {
                            id: notificationsCheck
                            objectName: "notificationsCheck"
                            Layout.fillWidth: true
                            text: qsTr("Notify me of incoming calls and messages")
                            checked: backend.notificationsEnabled
                            KeyNavigation.up: closeActionSelect.focusTarget
                            KeyNavigation.down: raiseOnCallCheck
                            onToggled: backend.notificationsEnabled = checked
                        }

                        CheckBox {
                            id: raiseOnCallCheck
                            objectName: "raiseOnCallCheck"
                            visible: Qt.platform.os !== "android"
                            Layout.fillWidth: true
                            text: qsTr("Bring window to front on incoming calls")
                            checked: backend.raiseOnIncomingCall
                            KeyNavigation.up: notificationsCheck
                            KeyNavigation.down: updatesCheck.visible ? updatesCheck : null
                            onToggled: backend.raiseOnIncomingCall = checked
                        }

                        Rectangle {
                            visible: updater.supported
                            Layout.fillWidth: true
                            Layout.preferredHeight: 1
                            color: root.hairline
                        }

                        Label {
                            visible: updater.supported
                            text: qsTr("Updates")
                            font.pixelSize: 12
                            font.weight: Font.Medium
                            color: root.mutedText
                            Layout.fillWidth: true
                        }

                        CheckBox {
                            id: updatesCheck
                            objectName: "updatesCheck"
                            visible: updater.supported
                            Layout.fillWidth: true
                            text: qsTr("Look for new versions on GitHub once a day")
                            checked: updater.enabled
                            KeyNavigation.up: raiseOnCallCheck.visible ? raiseOnCallCheck : notificationsCheck
                            onToggled: updater.enabled = checked
                        }
                    }
                }
            }

            // Tab 1: Audio & Video Devices, live mic meter, speaker test, volumes, noise suppression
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
                            navDown: refreshBtn
                            onActivated: idx => {
                                if (idx >= 0 && idx < backend.videoCaptureDevices.length)
                                    backend.setVideoDevice(backend.videoCaptureDevices[idx].id)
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

            // Tab 4: About Omasip (modeled after Omajim's AboutDialog)
            Item {
                Flickable {
                    anchors.fill: parent
                    clip: true
                    contentWidth: width
                    contentHeight: aboutCol.implicitHeight
                    boundsBehavior: Flickable.StopAtBounds
                    ScrollBar.vertical: ScrollBar { policy: ScrollBar.AsNeeded }

                    ColumnLayout {
                        id: aboutCol
                        width: parent.width - 10
                        spacing: 10

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 12

                            Rectangle {
                                Layout.preferredWidth: 44
                                Layout.preferredHeight: 44
                                radius: 10
                                color: "#101010"
                                border.color: root.hairline
                                border.width: 1

                                AppIcon {
                                    anchors.centerIn: parent
                                    width: 24
                                    height: 24
                                    name: "phone"
                                    color: "#f5f1e8"
                                }
                            }

                            ColumnLayout {
                                Layout.fillWidth: true
                                spacing: 2
                                Label {
                                    text: "Omasip"
                                    font.pixelSize: 18
                                    font.weight: Font.DemiBold
                                }
                                Label {
                                    text: qsTr("Version %1").arg(backend.appVersion)
                                    font.pixelSize: 12
                                    color: root.mutedText
                                }
                            }
                        }

                        Label {
                            Layout.fillWidth: true
                            text: qsTr("SIP audio, video and messaging softphone for desktop and Android.")
                            font.pixelSize: 13
                            color: theme.foreground
                            wrapMode: Text.Wrap
                        }

                        GridLayout {
                            Layout.fillWidth: true
                            Layout.topMargin: 4
                            columns: 2
                            columnSpacing: 16
                            rowSpacing: 6

                            Label { text: qsTr("Developed by"); color: root.mutedText; font.pixelSize: 13 }
                            Label { Layout.fillWidth: true; text: "Higor Henrique Prata Gonçalves"; font.pixelSize: 13; wrapMode: Text.Wrap }

                            Label { text: qsTr("Inspired by"); color: root.mutedText; font.pixelSize: 13 }
                            Label {
                                Layout.fillWidth: true
                                textFormat: Text.StyledText
                                linkColor: theme.accent
                                font.pixelSize: 13
                                wrapMode: Text.Wrap
                                text: root.aboutLink("https://github.com/higorhgon/omajim", "Omajim") + " & " + root.aboutLink("https://www.linphone.org", "Linphone")
                                onLinkActivated: url => Qt.openUrlExternally(url)
                                HoverHandler { cursorShape: parent.hoveredLink !== "" ? Qt.PointingHandCursor : Qt.ArrowCursor }
                            }

                            Label { text: qsTr("SIP engine"); color: root.mutedText; font.pixelSize: 13 }
                            Label { Layout.fillWidth: true; text: backend.engineName; font.pixelSize: 13; wrapMode: Text.Wrap }

                            Label { text: qsTr("License"); color: root.mutedText; font.pixelSize: 13 }
                            Label { Layout.fillWidth: true; text: "MIT"; font.pixelSize: 13 }
                        }

                        Rectangle {
                            Layout.fillWidth: true
                            Layout.topMargin: 4
                            Layout.preferredHeight: 1
                            color: root.hairline
                        }

                        Label {
                            text: qsTr("Credits")
                            font.pixelSize: 14
                            font.weight: Font.DemiBold
                            Layout.fillWidth: true
                        }

                        Repeater {
                            model: [
                                { name: "PJSIP", url: "https://www.pjsip.org", role: qsTr("SIP signaling, RTP and media stack") },
                                { name: "bcg729", url: "https://www.linphone.org/technical-corner/bcg729", role: qsTr("G.729 audio codec") },
                                { name: "Qt", url: "https://www.qt.io", role: qsTr("interface and toolkit") },
                                { name: "Omarchy", url: "https://omarchy.org", role: qsTr("theme and desktop integration") }
                            ]
                            delegate: Label {
                                required property var modelData
                                Layout.fillWidth: true
                                textFormat: Text.StyledText
                                linkColor: theme.accent
                                font.pixelSize: 13
                                wrapMode: Text.Wrap
                                text: root.aboutLink(modelData.url, modelData.name)
                                    + "<font color=\"" + root.mutedText + "\"> — " + modelData.role + "</font>"
                                onLinkActivated: url => Qt.openUrlExternally(url)
                                HoverHandler { cursorShape: parent.hoveredLink !== "" ? Qt.PointingHandCursor : Qt.ArrowCursor }
                            }
                        }

                        Rectangle {
                            visible: updater.supported
                            Layout.fillWidth: true
                            Layout.topMargin: 4
                            Layout.preferredHeight: 1
                            color: root.hairline
                        }

                        Label {
                            visible: updater.supported
                            text: qsTr("Updates")
                            font.pixelSize: 14
                            font.weight: Font.DemiBold
                            Layout.fillWidth: true
                        }

                        RowLayout {
                            id: aboutUpdatesRow
                            visible: updater.supported
                            Layout.fillWidth: true
                            spacing: 10
                            readonly property bool busy: updater.state === "downloading"
                                || updater.state === "installing"
                                || updater.checkState === "checking"
                            readonly property bool found: updater.latestVersion !== ""

                            Label {
                                Layout.fillWidth: true
                                font.pixelSize: 12
                                color: root.mutedText
                                wrapMode: Text.Wrap
                                text: updater.state === "downloading"
                                    ? qsTr("Downloading Omasip %1… %2%").arg(updater.latestVersion).arg(Math.round(updater.progress * 100))
                                    : updater.state === "installing"
                                        ? qsTr("Installing Omasip %1…").arg(updater.latestVersion)
                                        : updater.state === "failed"
                                            ? qsTr("Omasip %1 couldn't be installed: %2").arg(updater.latestVersion).arg(updater.errorText)
                                            : aboutUpdatesRow.found
                                                ? qsTr("Omasip %1 is available.").arg(updater.latestVersion)
                                                : updater.checkState === "checking"
                                                    ? qsTr("Looking for a new version…")
                                                    : updater.checkState === "current"
                                                        ? qsTr("Omasip %1 is the latest version.").arg(updater.currentVersion)
                                                        : updater.checkState === "failed"
                                                            ? qsTr("Couldn't look for a new version: %1").arg(updater.checkError)
                                                            : qsTr("This is Omasip %1.").arg(updater.currentVersion)
                            }

                            AppButton {
                                objectName: "aboutUpdateButton"
                                primary: aboutUpdatesRow.found
                                enabled: !aboutUpdatesRow.busy
                                implicitHeight: 34
                                text: !aboutUpdatesRow.found
                                    ? qsTr("Check for updates")
                                    : !updater.canInstall
                                        ? qsTr("Download")
                                        : updater.state === "failed"
                                            ? qsTr("Try again")
                                            : qsTr("Update and restart")
                                onClicked: aboutUpdatesRow.found ? updater.update() : updater.checkNow()
                            }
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
                visible: root.currentTab === 1
                text: qsTr("Refresh")
                implicitHeight: 36
                KeyNavigation.up: cameraSelect.interactive ? cameraSelect.focusTarget
                                : speakerSelect.interactive ? speakerSelect.focusTarget
                                : micSelect.interactive ? micSelect.focusTarget
                                : prefsTabs
                onClicked: backend.refreshDevices()
            }
        }
    }
}
