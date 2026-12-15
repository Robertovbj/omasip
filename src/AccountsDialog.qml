import QtQuick
import QtQuick.Controls
import QtQuick.Controls.Material
import QtQuick.Layouts

Dialog {
    id: root
    anchors.centerIn: Overlay.overlay
    modal: true
    focus: true
    title: qsTr("SIP Accounts")
    standardButtons: Dialog.Close

    Material.theme: theme.light ? Material.Light : Material.Dark
    Material.accent: theme.accent
    Material.background: theme.background
    Material.foreground: theme.foreground

    readonly property bool rightToLeft: Qt.application.layoutDirection === Qt.RightToLeft
    property string editingId: ""

    function resetForm() {
        editingId = ""
        displayNameField.text = ""
        usernameField.text = ""
        domainField.text = ""
        passwordField.text = ""
        transportBox.currentIndex = 0
        portField.text = "5060"
        proxyField.text = ""
        srtpBox.currentIndex = 1
        autoRegCheck.checked = true
    }

    function loadAccount(acc) {
        editingId = acc.id
        displayNameField.text = acc.displayName
        usernameField.text = acc.username
        domainField.text = acc.domain
        passwordField.text = ""
        const tIdx = ["udp", "tcp", "tls"].indexOf(acc.transport)
        transportBox.currentIndex = tIdx >= 0 ? tIdx : 0
        portField.text = String(acc.port || 5060)
        proxyField.text = acc.outboundProxy || ""
        const sIdx = ["disabled", "optional", "mandatory"].indexOf(acc.srtp)
        srtpBox.currentIndex = sIdx >= 0 ? sIdx : 1
        autoRegCheck.checked = acc.autoRegister
    }

    onOpened: usernameField.forceActiveFocus()

    background: Rectangle {
        color: theme.background
        border.color: theme.colors.muted || theme.foreground
        border.width: 1
        radius: theme.radius
    }

    contentItem: ColumnLayout {
        implicitWidth: 560
        spacing: 14
        LayoutMirroring.enabled: root.rightToLeft
        LayoutMirroring.childrenInherit: true

        ListView {
            id: accountList
            Layout.fillWidth: true
            Layout.preferredHeight: Math.min(180, Math.max(56, count * 54))
            clip: true
            spacing: 6
            model: backend.accounts

            delegate: Rectangle {
                required property var modelData
                width: ListView.view.width
                height: 48
                radius: Math.min(4, theme.radius)
                color: modelData.active ? (theme.colors.selection || theme.background) : "transparent"
                border.color: theme.colors.muted || theme.foreground
                border.width: 1

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 10
                    anchors.rightMargin: 10
                    spacing: 8

                    Rectangle {
                        Layout.preferredWidth: 10
                        Layout.preferredHeight: 10
                        radius: 5
                        color: modelData.state === "registered"
                            ? (theme.colors.green || "#4CAF50")
                            : modelData.state === "failed"
                                ? (theme.colors.red || "#F44336")
                                : (theme.colors.muted || theme.foreground)
                    }

                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 0
                        Label {
                            text: modelData.displayName !== "" ? modelData.displayName : modelData.aor
                            font.bold: true
                            elide: Text.ElideRight
                            Layout.fillWidth: true
                        }
                        Label {
                            text: modelData.aor + " · " + modelData.transport.toUpperCase()
                            font.pixelSize: 11
                            color: theme.colors.muted || theme.foreground
                            elide: Text.ElideRight
                            Layout.fillWidth: true
                        }
                    }

                    Button {
                        text: modelData.active ? qsTr("Active") : qsTr("Use")
                        enabled: !modelData.active
                        flat: true
                        Material.roundedScale: theme.radius
                        onClicked: backend.setActiveAccount(modelData.id)
                    }
                    Button {
                        text: qsTr("Edit")
                        flat: true
                        Material.roundedScale: theme.radius
                        onClicked: root.loadAccount(modelData)
                    }
                    Button {
                        text: qsTr("Remove")
                        flat: true
                        Material.roundedScale: theme.radius
                        onClicked: backend.deleteAccount(modelData.id)
                    }
                }
            }

            Label {
                anchors.centerIn: parent
                visible: accountList.count === 0
                text: qsTr("No SIP accounts configured yet")
                color: theme.colors.muted || theme.foreground
            }
        }

        Rectangle {
            Layout.fillWidth: true
            Layout.preferredHeight: 1
            color: theme.colors.muted || theme.foreground
            opacity: 0.3
        }

        GridLayout {
            Layout.fillWidth: true
            columns: 2
            columnSpacing: 10
            rowSpacing: 6

            TextField {
                id: displayNameField
                Layout.fillWidth: true
                placeholderText: qsTr("Display name")
                Material.roundedScale: theme.radius
            }
            TextField {
                id: usernameField
                objectName: "accountUsernameField"
                Layout.fillWidth: true
                placeholderText: qsTr("Extension / Username")
                Material.roundedScale: theme.radius
            }
            TextField {
                id: domainField
                objectName: "accountDomainField"
                Layout.fillWidth: true
                placeholderText: qsTr("SIP server / Domain")
                Material.roundedScale: theme.radius
            }
            TextField {
                id: passwordField
                Layout.fillWidth: true
                placeholderText: qsTr("Password (stored in keyring)")
                echoMode: TextInput.Password
                Material.roundedScale: theme.radius
            }
            ComboBox {
                id: transportBox
                Layout.fillWidth: true
                model: ["UDP", "TCP", "TLS"]
                Material.roundedScale: theme.radius
                onCurrentIndexChanged: {
                    if (portField.text === "5060" || portField.text === "5061")
                        portField.text = currentIndex === 2 ? "5061" : "5060"
                }
            }
            TextField {
                id: portField
                Layout.fillWidth: true
                placeholderText: qsTr("Port")
                text: "5060"
                Material.roundedScale: theme.radius
            }
            TextField {
                id: proxyField
                Layout.fillWidth: true
                placeholderText: qsTr("Outbound proxy (optional)")
                Material.roundedScale: theme.radius
            }
            ComboBox {
                id: srtpBox
                Layout.fillWidth: true
                model: [qsTr("SRTP disabled"), qsTr("SRTP optional"), qsTr("SRTP mandatory")]
                currentIndex: 1
                Material.roundedScale: theme.radius
            }
        }

        RowLayout {
            Layout.fillWidth: true
            spacing: 10

            CheckBox {
                id: autoRegCheck
                text: qsTr("Register automatically")
                checked: true
                Layout.fillWidth: true
            }
            Button {
                text: qsTr("Clear")
                flat: true
                Material.roundedScale: theme.radius
                onClicked: root.resetForm()
            }
            Button {
                objectName: "saveAccountButton"
                highlighted: true
                enabled: usernameField.text.trim() !== "" && domainField.text.trim() !== ""
                Material.roundedScale: theme.radius
                contentItem: Label {
                    text: root.editingId === "" ? qsTr("Add account") : qsTr("Save account")
                    color: parent.enabled ? theme.accentForeground : (theme.colors.muted || theme.foreground)
                    horizontalAlignment: Text.AlignHCenter
                    verticalAlignment: Text.AlignVCenter
                }
                onClicked: {
                    const transports = ["udp", "tcp", "tls"]
                    const srtps = ["disabled", "optional", "mandatory"]
                    backend.saveAccount(
                        root.editingId,
                        displayNameField.text,
                        usernameField.text,
                        domainField.text,
                        passwordField.text,
                        transports[transportBox.currentIndex],
                        parseInt(portField.text) || 5060,
                        proxyField.text,
                        "",
                        srtps[srtpBox.currentIndex],
                        autoRegCheck.checked
                    )
                    root.resetForm()
                }
            }
        }
    }
}
