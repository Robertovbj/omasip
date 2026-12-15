import QtQuick
import QtQuick.Controls
import QtQuick.Controls.Material
import QtQuick.Layouts

ApplicationWindow {
    id: win
    width: 980
    height: 680
    minimumWidth: 720
    minimumHeight: 480
    visible: true
    title: "Omasip"
    color: theme.background

    Material.theme: theme.light ? Material.Light : Material.Dark
    Material.accent: theme.accent
    Material.background: theme.background
    Material.foreground: theme.foreground

    readonly property bool rightToLeft: Qt.application.layoutDirection === Qt.RightToLeft
    // Sidebar tab: 0 = Recents, 1 = Contacts, 2 = Messages
    property int sidebarTab: 0
    // Right pane: 0 = Dialpad, 1 = Active Call, 2 = Messages thread
    property int manualRightMode: 0
    readonly property int rightMode: backend.inCall ? 1 : manualRightMode
    property bool showInCallKeypad: false
    property bool engineBannerDismissed: false

    readonly property bool dialogOpen: shortcutsOverlay.opened || accountsDialog.opened
                                       || preferencesDialog.opened || contactDialog.opened
                                       || transferDialog.opened
    readonly property bool typing: dialogOpen
                                   || searchField.activeFocus
                                   || dialField.activeFocus
                                   || chatInput.activeFocus

    function accountStatusLabel(state) {
        if (state === "registered")
            return qsTr("Registered")
        if (state === "registering")
            return qsTr("Registering…")
        if (state === "failed")
            return qsTr("Registration failed")
        return qsTr("Offline")
    }

    function callStateLabel(state, onHold) {
        if (onHold)
            return qsTr("On hold")
        if (state === "calling")
            return qsTr("Calling…")
        if (state === "early")
            return qsTr("Ringing…")
        if (state === "confirmed")
            return qsTr("Connected")
        return qsTr("Disconnected")
    }

    function formatTimestamp(epochSeconds) {
        void translator.language
        if (!epochSeconds || epochSeconds <= 0)
            return ""
        const date = new Date(epochSeconds * 1000)
        return date.toLocaleTimeString(Qt.locale(), Locale.ShortFormat)
    }

    function formatDuration(secs) {
        const m = Math.floor(secs / 60)
        const s = secs % 60
        return (m < 10 ? "0" : "") + m + ":" + (s < 10 ? "0" : "") + s
    }

    // Shortcuts
    Shortcut { sequence: "?"; enabled: !win.typing; onActivated: shortcutsOverlay.open() }
    Shortcut { sequence: "F1"; onActivated: shortcutsOverlay.open() }
    Shortcut { sequence: "Ctrl+K"; onActivated: searchField.forceActiveFocus() }
    Shortcut { sequence: "Ctrl+N"; onActivated: contactDialog.openNew("") }
    Shortcut { sequence: "Ctrl+A"; onActivated: accountsDialog.open() }
    Shortcut { sequence: "Ctrl+,"; onActivated: preferencesDialog.open() }
    Shortcut { sequence: "Ctrl+Q"; onActivated: Qt.quit() }

    Shortcut { sequence: "1"; enabled: !win.typing && !backend.inCall; onActivated: win.sidebarTab = 0 }
    Shortcut { sequence: "2"; enabled: !win.typing && !backend.inCall; onActivated: win.sidebarTab = 1 }
    Shortcut { sequence: "3"; enabled: !win.typing && !backend.inCall; onActivated: win.sidebarTab = 2 }
    Shortcut { sequence: "A"; enabled: !win.typing && backend.incomingRinging; onActivated: backend.answerIncoming(false) }
    Shortcut { sequence: "M"; enabled: !win.typing && backend.inCall; onActivated: backend.toggleMute() }
    Shortcut { sequence: "H"; enabled: !win.typing && backend.inCall; onActivated: backend.toggleHold() }
    Shortcut { sequence: "V"; enabled: !win.typing && backend.inCall; onActivated: backend.toggleVideo() }
    Shortcut { sequence: "T"; enabled: !win.typing && backend.inCall; onActivated: transferDialog.open() }
    Shortcut {
        sequence: "Escape"
        enabled: !win.dialogOpen
        onActivated: {
            if (backend.incomingRinging)
                backend.declineIncoming()
            else if (backend.inCall)
                backend.hangup()
            else if (win.manualRightMode !== 0)
                win.manualRightMode = 0
        }
    }
    Shortcut { sequence: "Q"; enabled: !win.typing && !backend.inCall; onActivated: Qt.quit() }

    Item {
        anchors.fill: parent
        LayoutMirroring.enabled: win.rightToLeft
        LayoutMirroring.childrenInherit: true

        ColumnLayout {
            anchors.fill: parent
            spacing: 0

            // Incoming call banner
            Rectangle {
                objectName: "incomingBanner"
                visible: backend.incomingRinging
                Layout.fillWidth: true
                Layout.preferredHeight: 60
                color: theme.accent

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 16
                    anchors.rightMargin: 16
                    spacing: 12

                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 2
                        Label {
                            text: backend.incomingVideo ? qsTr("Incoming video call") : qsTr("Incoming call")
                            color: theme.accentForeground
                            font.pixelSize: 11
                            font.bold: true
                        }
                        Label {
                            text: backend.incomingRemoteName
                            color: theme.accentForeground
                            font.pixelSize: 15
                            font.bold: true
                            elide: Text.ElideRight
                            Layout.fillWidth: true
                        }
                    }

                    Button {
                        objectName: "answerButton"
                        text: qsTr("Answer")
                        Material.roundedScale: theme.radius
                        onClicked: backend.answerIncoming(false)
                    }
                    Button {
                        visible: backend.incomingVideo
                        text: qsTr("Answer video")
                        Material.roundedScale: theme.radius
                        onClicked: backend.answerIncoming(true)
                    }
                    Button {
                        objectName: "declineButton"
                        text: qsTr("Decline")
                        Material.roundedScale: theme.radius
                        onClicked: backend.declineIncoming()
                    }
                }
            }

            // Missing PJSIP notice when built without libpjproject
            Rectangle {
                visible: !backend.realEngine && backend.engineWarning !== "" && !win.engineBannerDismissed
                Layout.fillWidth: true
                Layout.preferredHeight: 38
                color: theme.colors.selection || theme.background

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 14
                    anchors.rightMargin: 10
                    spacing: 8

                    Label {
                        text: qsTr("PJSIP is not linked in this build — install libpjproject and rebuild to place live SIP calls.")
                        font.pixelSize: 12
                        elide: Text.ElideRight
                        Layout.fillWidth: true
                    }
                    ToolButton {
                        text: "×"
                        Material.roundedScale: theme.radius
                        onClicked: win.engineBannerDismissed = true
                    }
                }
            }

            // Main two-pane workspace
            RowLayout {
                Layout.fillWidth: true
                Layout.fillHeight: true
                spacing: 0

                // Left sidebar: account status, search, tabs, lists
                Rectangle {
                    Layout.preferredWidth: 320
                    Layout.fillHeight: true
                    color: theme.colors.lighter_background || theme.background

                    ColumnLayout {
                        anchors.fill: parent
                        anchors.margins: 12
                        spacing: 10

                        // Account header bar
                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 8

                            Rectangle {
                                Layout.preferredWidth: 10
                                Layout.preferredHeight: 10
                                radius: 5
                                color: backend.activeAccountState === "registered"
                                    ? (theme.colors.green || "#4CAF50")
                                    : backend.activeAccountState === "registering"
                                        ? (theme.colors.yellow || "#FFC107")
                                        : backend.activeAccountState === "failed"
                                            ? (theme.colors.red || "#F44336")
                                            : (theme.colors.muted || theme.foreground)
                            }

                            ColumnLayout {
                                Layout.fillWidth: true
                                spacing: 0
                                Label {
                                    objectName: "activeAccountLabel"
                                    text: backend.activeAccountLabel !== "" ? backend.activeAccountLabel : qsTr("No SIP account")
                                    font.bold: true
                                    font.pixelSize: 13
                                    elide: Text.ElideRight
                                    Layout.fillWidth: true
                                }
                                Label {
                                    text: win.accountStatusLabel(backend.activeAccountState)
                                    font.pixelSize: 11
                                    color: theme.colors.muted || theme.foreground
                                    elide: Text.ElideRight
                                    Layout.fillWidth: true
                                }
                            }

                            ToolButton {
                                objectName: "accountsButton"
                                implicitWidth: 38
                                leftPadding: 4
                                rightPadding: 4
                                text: qsTr("SIP")
                                ToolTip.visible: hovered
                                ToolTip.text: qsTr("Manage SIP accounts")
                                Material.roundedScale: theme.radius
                                onClicked: accountsDialog.open()
                            }
                            ToolButton {
                                objectName: "devicesButton"
                                implicitWidth: 34
                                leftPadding: 4
                                rightPadding: 4
                                text: "⚙"
                                ToolTip.visible: hovered
                                ToolTip.text: qsTr("Audio and video devices")
                                Material.roundedScale: theme.radius
                                onClicked: preferencesDialog.open()
                            }
                            ToolButton {
                                objectName: "shortcutsButton"
                                implicitWidth: 34
                                leftPadding: 4
                                rightPadding: 4
                                text: "?"
                                ToolTip.visible: hovered
                                ToolTip.text: qsTr("Keyboard shortcuts")
                                Material.roundedScale: theme.radius
                                onClicked: shortcutsOverlay.open()
                            }
                        }

                        // Search field
                        TextField {
                            id: searchField
                            objectName: "searchField"
                            Layout.fillWidth: true
                            placeholderText: qsTr("Search contacts, calls, messages…")
                            text: backend.searchQuery
                            Material.roundedScale: theme.radius
                            onTextChanged: backend.searchQuery = text
                        }

                        // Sidebar mode tabs
                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 4

                            Repeater {
                                model: [qsTr("Recents"), qsTr("Contacts"), qsTr("Messages")]
                                delegate: Button {
                                    required property int index
                                    required property string modelData
                                    Layout.fillWidth: true
                                    highlighted: win.sidebarTab === index
                                    flat: win.sidebarTab !== index
                                    Material.roundedScale: theme.radius
                                    contentItem: Label {
                                        text: modelData
                                        font.pixelSize: 12
                                        font.bold: win.sidebarTab === index
                                        color: win.sidebarTab === index ? theme.accentForeground : theme.foreground
                                        horizontalAlignment: Text.AlignHCenter
                                        verticalAlignment: Text.AlignVCenter
                                        elide: Text.ElideRight
                                    }
                                    onClicked: win.sidebarTab = index
                                }
                            }
                        }

                        // Tab contents
                        StackLayout {
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            currentIndex: win.sidebarTab

                            // 0: Recents
                            Item {
                                ColumnLayout {
                                    anchors.fill: parent
                                    spacing: 6

                                    ListView {
                                        id: historyList
                                        objectName: "historyList"
                                        Layout.fillWidth: true
                                        Layout.fillHeight: true
                                        clip: true
                                        spacing: 4
                                        model: backend.callHistory

                                        delegate: Rectangle {
                                            required property var modelData
                                            width: ListView.view.width
                                            height: 54
                                            radius: Math.min(4, theme.radius)
                                            color: hoverRec.hovered ? (theme.colors.selection || theme.background) : "transparent"

                                            HoverHandler { id: hoverRec }

                                            RowLayout {
                                                anchors.fill: parent
                                                anchors.leftMargin: 8
                                                anchors.rightMargin: 8
                                                spacing: 8

                                                Label {
                                                    text: modelData.direction === "incoming" ? "↙" : "↗"
                                                    font.pixelSize: 16
                                                    color: modelData.status === "missed"
                                                        ? (theme.colors.red || "#F44336")
                                                        : (theme.colors.green || "#4CAF50")
                                                }

                                                ColumnLayout {
                                                    Layout.fillWidth: true
                                                    spacing: 1
                                                    Label {
                                                        text: modelData.remoteName
                                                        font.bold: true
                                                        elide: Text.ElideRight
                                                        Layout.fillWidth: true
                                                    }
                                                    Label {
                                                        text: win.formatTimestamp(modelData.startedAt)
                                                              + (modelData.duration > 0 ? " · " + win.formatDuration(modelData.duration) : "")
                                                        font.pixelSize: 11
                                                        color: theme.colors.muted || theme.foreground
                                                        elide: Text.ElideRight
                                                        Layout.fillWidth: true
                                                    }
                                                }

                                                ToolButton {
                                                    text: "📞"
                                                    Material.roundedScale: theme.radius
                                                    onClicked: backend.dial(modelData.remoteUri, false)
                                                }
                                            }
                                        }

                                        Label {
                                            anchors.centerIn: parent
                                            visible: historyList.count === 0
                                            text: qsTr("No recent calls")
                                            color: theme.colors.muted || theme.foreground
                                        }
                                    }

                                    Button {
                                        visible: historyList.count > 0
                                        Layout.fillWidth: true
                                        flat: true
                                        text: qsTr("Clear history")
                                        Material.roundedScale: theme.radius
                                        onClicked: backend.clearCallHistory()
                                    }
                                }
                            }

                            // 1: Contacts
                            Item {
                                ColumnLayout {
                                    anchors.fill: parent
                                    spacing: 6

                                    ListView {
                                        id: contactsList
                                        objectName: "contactsList"
                                        Layout.fillWidth: true
                                        Layout.fillHeight: true
                                        clip: true
                                        spacing: 4
                                        model: backend.contacts

                                        delegate: Rectangle {
                                            required property var modelData
                                            width: ListView.view.width
                                            height: 56
                                            radius: Math.min(4, theme.radius)
                                            color: hoverContact.hovered ? (theme.colors.selection || theme.background) : "transparent"

                                            HoverHandler { id: hoverContact }

                                            RowLayout {
                                                anchors.fill: parent
                                                anchors.leftMargin: 8
                                                anchors.rightMargin: 6
                                                spacing: 6

                                                ColumnLayout {
                                                    Layout.fillWidth: true
                                                    spacing: 1
                                                    Label {
                                                        text: (modelData.favorite ? "★ " : "") + modelData.name
                                                        font.bold: true
                                                        elide: Text.ElideRight
                                                        Layout.fillWidth: true
                                                    }
                                                    Label {
                                                        text: modelData.extension !== "" ? modelData.extension : modelData.uri
                                                        font.pixelSize: 11
                                                        color: theme.colors.muted || theme.foreground
                                                        elide: Text.ElideRight
                                                        Layout.fillWidth: true
                                                    }
                                                }

                                                ToolButton {
                                                    text: "📞"
                                                    Material.roundedScale: theme.radius
                                                    onClicked: backend.dial(modelData.uri, false)
                                                }
                                                ToolButton {
                                                    text: "💬"
                                                    Material.roundedScale: theme.radius
                                                    onClicked: {
                                                        backend.openChat(modelData.uri, modelData.name)
                                                        win.manualRightMode = 2
                                                    }
                                                }
                                                ToolButton {
                                                    text: "✎"
                                                    Material.roundedScale: theme.radius
                                                    onClicked: contactDialog.openEdit(modelData)
                                                }
                                            }
                                        }

                                        Label {
                                            anchors.centerIn: parent
                                            visible: contactsList.count === 0
                                            text: qsTr("No contacts yet")
                                            color: theme.colors.muted || theme.foreground
                                        }
                                    }

                                    Button {
                                        objectName: "newContactButton"
                                        Layout.fillWidth: true
                                        highlighted: true
                                        Material.roundedScale: theme.radius
                                        contentItem: Label {
                                            text: qsTr("New contact")
                                            color: theme.accentForeground
                                            horizontalAlignment: Text.AlignHCenter
                                            verticalAlignment: Text.AlignVCenter
                                        }
                                        onClicked: contactDialog.openNew("")
                                    }
                                }
                            }

                            // 2: Messages
                            Item {
                                ColumnLayout {
                                    anchors.fill: parent
                                    spacing: 6

                                    ListView {
                                        id: conversationsList
                                        objectName: "conversationsList"
                                        Layout.fillWidth: true
                                        Layout.fillHeight: true
                                        clip: true
                                        spacing: 4
                                        model: backend.conversations

                                        delegate: Rectangle {
                                            required property var modelData
                                            width: ListView.view.width
                                            height: 58
                                            radius: Math.min(4, theme.radius)
                                            color: (backend.currentChatUri === modelData.peerUri && win.rightMode === 2)
                                                ? (theme.colors.selection || theme.background)
                                                : hoverConv.hovered
                                                    ? (theme.colors.selection || theme.background)
                                                    : "transparent"

                                            HoverHandler { id: hoverConv }

                                            MouseArea {
                                                anchors.fill: parent
                                                onClicked: {
                                                    backend.openChat(modelData.peerUri, modelData.peerName)
                                                    win.manualRightMode = 2
                                                }
                                            }

                                            ColumnLayout {
                                                anchors.fill: parent
                                                anchors.margins: 8
                                                spacing: 2
                                                RowLayout {
                                                    Layout.fillWidth: true
                                                    Label {
                                                        text: modelData.peerName
                                                        font.bold: true
                                                        elide: Text.ElideRight
                                                        Layout.fillWidth: true
                                                    }
                                                    Label {
                                                        text: win.formatTimestamp(modelData.sentAt)
                                                        font.pixelSize: 11
                                                        color: theme.colors.muted || theme.foreground
                                                    }
                                                }
                                                Label {
                                                    text: modelData.lastBody
                                                    font.pixelSize: 12
                                                    color: theme.colors.muted || theme.foreground
                                                    elide: Text.ElideRight
                                                    Layout.fillWidth: true
                                                }
                                            }
                                        }

                                        Label {
                                            anchors.centerIn: parent
                                            visible: conversationsList.count === 0
                                            text: qsTr("No SIP messages yet")
                                            color: theme.colors.muted || theme.foreground
                                        }
                                    }
                                }
                            }
                        }
                    }
                }

                // Divider
                Rectangle {
                    Layout.preferredWidth: 1
                    Layout.fillHeight: true
                    color: theme.colors.muted || theme.foreground
                    opacity: 0.25
                }

                // Right pane: Dialpad / Active Call / Message Thread
                StackLayout {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    currentIndex: win.rightMode

                    // Mode 0: Dialpad
                    Item {
                        ColumnLayout {
                            anchors.centerIn: parent
                            width: Math.min(parent.width - 48, 360)
                            spacing: 16

                            RowLayout {
                                Layout.fillWidth: true
                                spacing: 6

                                TextField {
                                    id: dialField
                                    objectName: "dialField"
                                    Layout.fillWidth: true
                                    font.pixelSize: 20
                                    placeholderText: qsTr("Extension or SIP URI")
                                    text: backend.dialText
                                    Material.roundedScale: theme.radius
                                    onTextChanged: backend.dialText = text
                                    onAccepted: backend.dial(text, false)
                                }
                                ToolButton {
                                    text: "⌫"
                                    enabled: backend.dialText !== ""
                                    Material.roundedScale: theme.radius
                                    onClicked: backend.backspaceDial()
                                }
                            }

                            GridLayout {
                                Layout.fillWidth: true
                                LayoutMirroring.enabled: false
                                LayoutMirroring.childrenInherit: true
                                columns: 3
                                columnSpacing: 10
                                rowSpacing: 10

                                Repeater {
                                    model: [
                                        { d: "1", sub: "" },
                                        { d: "2", sub: "ABC" },
                                        { d: "3", sub: "DEF" },
                                        { d: "4", sub: "GHI" },
                                        { d: "5", sub: "JKL" },
                                        { d: "6", sub: "MNO" },
                                        { d: "7", sub: "PQRS" },
                                        { d: "8", sub: "TUV" },
                                        { d: "9", sub: "WXYZ" },
                                        { d: "*", sub: "" },
                                        { d: "0", sub: "+" },
                                        { d: "#", sub: "" }
                                    ]
                                    delegate: Button {
                                        required property var modelData
                                        Layout.fillWidth: true
                                        Layout.preferredHeight: 58
                                        Material.roundedScale: theme.radius
                                        contentItem: ColumnLayout {
                                            spacing: 0
                                            Label {
                                                text: modelData.d
                                                font.pixelSize: 20
                                                font.bold: true
                                                Layout.alignment: Qt.AlignHCenter
                                            }
                                            Label {
                                                visible: modelData.sub !== ""
                                                text: modelData.sub
                                                font.pixelSize: 10
                                                color: theme.colors.muted || theme.foreground
                                                Layout.alignment: Qt.AlignHCenter
                                            }
                                        }
                                        onClicked: backend.appendDigit(modelData.d)
                                    }
                                }
                            }

                            RowLayout {
                                Layout.fillWidth: true
                                spacing: 10

                                Button {
                                    objectName: "callButton"
                                    Layout.fillWidth: true
                                    Layout.preferredHeight: 48
                                    highlighted: true
                                    enabled: backend.dialText.trim() !== ""
                                    Material.roundedScale: theme.radius
                                    contentItem: Label {
                                        text: qsTr("Call")
                                        color: parent.enabled ? theme.accentForeground : (theme.colors.muted || theme.foreground)
                                        font.bold: true
                                        font.pixelSize: 15
                                        horizontalAlignment: Text.AlignHCenter
                                        verticalAlignment: Text.AlignVCenter
                                    }
                                    onClicked: backend.dial(backend.dialText, false)
                                }

                                Button {
                                    objectName: "videoCallButton"
                                    Layout.preferredHeight: 48
                                    enabled: backend.dialText.trim() !== ""
                                    text: qsTr("Video")
                                    Material.roundedScale: theme.radius
                                    onClicked: backend.dial(backend.dialText, true)
                                }

                                Button {
                                    objectName: "messageDialButton"
                                    Layout.preferredHeight: 48
                                    enabled: backend.dialText.trim() !== ""
                                    text: qsTr("Message")
                                    Material.roundedScale: theme.radius
                                    onClicked: {
                                        backend.openChat(backend.dialText)
                                        win.manualRightMode = 2
                                    }
                                }
                            }
                        }
                    }

                    // Mode 1: Active Call
                    Item {
                        ColumnLayout {
                            anchors.fill: parent
                            anchors.margins: 28
                            spacing: 18

                            // Multi-call bar when more than one call is active
                            RowLayout {
                                visible: backend.activeCalls.length > 1
                                Layout.fillWidth: true
                                spacing: 8

                                Repeater {
                                    model: backend.activeCalls
                                    delegate: Button {
                                        required property var modelData
                                        highlighted: modelData.active
                                        Material.roundedScale: theme.radius
                                        contentItem: Label {
                                            text: modelData.remoteName + (modelData.onHold ? " (" + qsTr("On hold") + ")" : "")
                                            color: modelData.active ? theme.accentForeground : theme.foreground
                                            horizontalAlignment: Text.AlignHCenter
                                            verticalAlignment: Text.AlignVCenter
                                        }
                                        onClicked: backend.switchActiveCall(modelData.callId)
                                    }
                                }
                            }

                            Item { Layout.fillHeight: true }

                            // Video frame area (only created when video is active)
                            Rectangle {
                                visible: backend.callVideoEnabled || backend.callRemoteVideoActive
                                Layout.fillWidth: true
                                Layout.preferredHeight: 240
                                radius: theme.radius
                                color: theme.colors.selection || theme.background
                                border.color: theme.colors.muted || theme.foreground
                                border.width: 1

                                ColumnLayout {
                                    anchors.centerIn: parent
                                    spacing: 6
                                    Label {
                                        text: qsTr("Video call active")
                                        font.bold: true
                                        font.pixelSize: 16
                                        Layout.alignment: Qt.AlignHCenter
                                    }
                                    Label {
                                        text: backend.callRemoteName
                                        color: theme.colors.muted || theme.foreground
                                        Layout.alignment: Qt.AlignHCenter
                                    }
                                }
                            }

                            ColumnLayout {
                                Layout.alignment: Qt.AlignHCenter
                                spacing: 6

                                Label {
                                    objectName: "activeCallName"
                                    text: backend.callRemoteName
                                    font.pixelSize: 26
                                    font.bold: true
                                    Layout.alignment: Qt.AlignHCenter
                                }
                                Label {
                                    text: backend.callRemoteUri
                                    color: theme.colors.muted || theme.foreground
                                    Layout.alignment: Qt.AlignHCenter
                                }
                                Label {
                                    objectName: "activeCallState"
                                    text: win.callStateLabel(backend.callState, backend.callOnHold)
                                          + (backend.callState === "confirmed" ? " · " + backend.callDurationText : "")
                                    font.pixelSize: 15
                                    color: theme.accent
                                    Layout.alignment: Qt.AlignHCenter
                                }
                            }

                            // Inline DTMF keypad during a call
                            GridLayout {
                                visible: win.showInCallKeypad
                                Layout.alignment: Qt.AlignHCenter
                                LayoutMirroring.enabled: false
                                LayoutMirroring.childrenInherit: true
                                columns: 3
                                columnSpacing: 8
                                rowSpacing: 8

                                Repeater {
                                    model: ["1", "2", "3", "4", "5", "6", "7", "8", "9", "*", "0", "#"]
                                    delegate: Button {
                                        required property string modelData
                                        Layout.preferredWidth: 64
                                        Layout.preferredHeight: 42
                                        text: modelData
                                        Material.roundedScale: theme.radius
                                        onClicked: backend.sendDtmf(modelData)
                                    }
                                }
                            }

                            // Call control buttons
                            RowLayout {
                                Layout.alignment: Qt.AlignHCenter
                                spacing: 10

                                Button {
                                    objectName: "muteButton"
                                    highlighted: backend.callMuted
                                    Material.roundedScale: theme.radius
                                    contentItem: Label {
                                        text: backend.callMuted ? qsTr("Unmute") : qsTr("Mute")
                                        color: backend.callMuted ? theme.accentForeground : theme.foreground
                                        horizontalAlignment: Text.AlignHCenter
                                        verticalAlignment: Text.AlignVCenter
                                    }
                                    onClicked: backend.toggleMute()
                                }
                                Button {
                                    objectName: "holdButton"
                                    highlighted: backend.callOnHold
                                    Material.roundedScale: theme.radius
                                    contentItem: Label {
                                        text: backend.callOnHold ? qsTr("Resume") : qsTr("Hold")
                                        color: backend.callOnHold ? theme.accentForeground : theme.foreground
                                        horizontalAlignment: Text.AlignHCenter
                                        verticalAlignment: Text.AlignVCenter
                                    }
                                    onClicked: backend.toggleHold()
                                }
                                Button {
                                    objectName: "videoToggleButton"
                                    highlighted: backend.callVideoEnabled
                                    Material.roundedScale: theme.radius
                                    contentItem: Label {
                                        text: qsTr("Video")
                                        color: backend.callVideoEnabled ? theme.accentForeground : theme.foreground
                                        horizontalAlignment: Text.AlignHCenter
                                        verticalAlignment: Text.AlignVCenter
                                    }
                                    onClicked: backend.toggleVideo()
                                }
                                Button {
                                    text: qsTr("Keypad")
                                    Material.roundedScale: theme.radius
                                    onClicked: win.showInCallKeypad = !win.showInCallKeypad
                                }
                                Button {
                                    text: qsTr("Transfer")
                                    Material.roundedScale: theme.radius
                                    onClicked: transferDialog.open()
                                }
                                Button {
                                    objectName: "hangupButton"
                                    Material.roundedScale: theme.radius
                                    background: Rectangle {
                                        color: theme.colors.red || "#E53935"
                                        radius: theme.radius
                                    }
                                    contentItem: Label {
                                        text: qsTr("Hang up")
                                        color: "#FFFFFF"
                                        font.bold: true
                                        horizontalAlignment: Text.AlignHCenter
                                        verticalAlignment: Text.AlignVCenter
                                    }
                                    onClicked: backend.hangup()
                                }
                            }

                            Item { Layout.fillHeight: true }
                        }
                    }

                    // Mode 2: SIP SIMPLE Messages thread
                    Item {
                        ColumnLayout {
                            anchors.fill: parent
                            anchors.margins: 16
                            spacing: 12

                            RowLayout {
                                Layout.fillWidth: true
                                spacing: 10

                                Button {
                                    text: qsTr("Dialpad")
                                    flat: true
                                    Material.roundedScale: theme.radius
                                    onClicked: win.manualRightMode = 0
                                }

                                ColumnLayout {
                                    Layout.fillWidth: true
                                    spacing: 0
                                    Label {
                                        objectName: "chatPeerName"
                                        text: backend.currentChatName
                                        font.bold: true
                                        font.pixelSize: 15
                                        elide: Text.ElideRight
                                        Layout.fillWidth: true
                                    }
                                    Label {
                                        text: backend.currentChatUri
                                        font.pixelSize: 11
                                        color: theme.colors.muted || theme.foreground
                                        elide: Text.ElideRight
                                        Layout.fillWidth: true
                                    }
                                }

                                Button {
                                    text: qsTr("Call")
                                    flat: true
                                    Material.roundedScale: theme.radius
                                    onClicked: backend.dial(backend.currentChatUri, false)
                                }
                                Button {
                                    text: qsTr("Video")
                                    flat: true
                                    Material.roundedScale: theme.radius
                                    onClicked: backend.dial(backend.currentChatUri, true)
                                }
                            }

                            Rectangle {
                                Layout.fillWidth: true
                                Layout.preferredHeight: 1
                                color: theme.colors.muted || theme.foreground
                                opacity: 0.25
                            }

                            ListView {
                                id: messageList
                                objectName: "messageList"
                                Layout.fillWidth: true
                                Layout.fillHeight: true
                                clip: true
                                spacing: 8
                                model: backend.currentMessages
                                onCountChanged: positionViewAtEnd()

                                delegate: Item {
                                    required property var modelData
                                    width: ListView.view.width
                                    height: bubble.height

                                    Rectangle {
                                        id: bubble
                                        width: Math.min(parent.width * 0.72, msgText.implicitWidth + 24)
                                        height: msgCol.implicitHeight + 16
                                        anchors.right: modelData.direction === "outgoing" ? parent.right : undefined
                                        anchors.left: modelData.direction !== "outgoing" ? parent.left : undefined
                                        radius: Math.min(10, theme.radius + 4)
                                        color: modelData.direction === "outgoing"
                                            ? theme.accent
                                            : (theme.colors.selection || theme.background)

                                        ColumnLayout {
                                            id: msgCol
                                            anchors.fill: parent
                                            anchors.margins: 8
                                            spacing: 2

                                            Label {
                                                id: msgText
                                                text: modelData.body
                                                wrapMode: Text.Wrap
                                                Layout.fillWidth: true
                                                color: modelData.direction === "outgoing" ? theme.accentForeground : theme.foreground
                                            }
                                            Label {
                                                text: win.formatTimestamp(modelData.sentAt)
                                                font.pixelSize: 10
                                                opacity: 0.75
                                                color: modelData.direction === "outgoing" ? theme.accentForeground : theme.foreground
                                                Layout.alignment: Qt.AlignRight
                                            }
                                        }
                                    }
                                }

                                Label {
                                    anchors.centerIn: parent
                                    visible: messageList.count === 0
                                    text: qsTr("Send a SIP message to start the conversation")
                                    color: theme.colors.muted || theme.foreground
                                }
                            }

                            RowLayout {
                                Layout.fillWidth: true
                                spacing: 8

                                TextField {
                                    id: chatInput
                                    objectName: "chatInput"
                                    Layout.fillWidth: true
                                    placeholderText: qsTr("Write a SIP message…")
                                    Material.roundedScale: theme.radius
                                    onAccepted: {
                                        if (text.trim() !== "") {
                                            backend.sendChatMessage(text)
                                            text = ""
                                        }
                                    }
                                }
                                Button {
                                    objectName: "sendMessageButton"
                                    highlighted: true
                                    enabled: chatInput.text.trim() !== ""
                                    Material.roundedScale: theme.radius
                                    contentItem: Label {
                                        text: qsTr("Send")
                                        color: parent.enabled ? theme.accentForeground : (theme.colors.muted || theme.foreground)
                                        horizontalAlignment: Text.AlignHCenter
                                        verticalAlignment: Text.AlignVCenter
                                    }
                                    onClicked: {
                                        backend.sendChatMessage(chatInput.text)
                                        chatInput.text = ""
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    ShortcutsOverlay { id: shortcutsOverlay; objectName: "shortcutsOverlay" }
    AccountsDialog { id: accountsDialog; objectName: "accountsDialog" }
    PreferencesDialog { id: preferencesDialog; objectName: "preferencesDialog" }
    ContactDialog { id: contactDialog; objectName: "contactDialog" }
    TransferDialog { id: transferDialog; objectName: "transferDialog" }
}
