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
    property int editingId: -1

    function openNew(prefillUri) {
        editingId = -1
        nameField.text = ""
        uriField.text = prefillUri || ""
        extensionField.text = ""
        notesField.text = ""
        favoriteCheck.checked = false
        open()
    }

    function openEdit(contact) {
        editingId = contact.id
        nameField.text = contact.name
        uriField.text = contact.uri
        extensionField.text = contact.extension || ""
        notesField.text = contact.notes || ""
        favoriteCheck.checked = Boolean(contact.favorite)
        open()
    }

    onOpened: nameField.forceInputFocus()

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
        implicitWidth: 400
        spacing: 14
        LayoutMirroring.enabled: root.rightToLeft
        LayoutMirroring.childrenInherit: true

        RowLayout {
            Layout.fillWidth: true
            spacing: 10
            AppIcon {
                Layout.preferredWidth: 18
                Layout.preferredHeight: 18
                name: "users"
                color: theme.accent
            }
            Label {
                text: root.editingId > 0 ? qsTr("Edit Contact") : qsTr("New Contact")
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
            id: nameField
            objectName: "contactNameField"
            Layout.fillWidth: true
            label: qsTr("Name")
        }
        AppTextField {
            id: uriField
            objectName: "contactUriField"
            Layout.fillWidth: true
            label: qsTr("SIP URI or extension (e.g. 1002)")
        }
        AppTextField {
            id: extensionField
            Layout.fillWidth: true
            label: qsTr("Short extension (optional)")
        }
        AppTextField {
            id: notesField
            Layout.fillWidth: true
            label: qsTr("Notes (optional)")
        }

        CheckBox {
            id: favoriteCheck
            text: qsTr("Favorite")
        }

        RowLayout {
            Layout.fillWidth: true
            spacing: 10

            AppButton {
                objectName: "deleteContactButton"
                visible: root.editingId > 0
                danger: true
                implicitHeight: 38
                iconName: "trash"
                text: qsTr("Delete")
                onClicked: deleteContactConfirm.open()
            }

            Item { Layout.fillWidth: true }

            AppButton {
                objectName: "saveContactButton"
                primary: true
                implicitHeight: 38
                enabled: uriField.text.trim() !== ""
                text: qsTr("Save")
                onClicked: {
                    backend.saveContact(
                        root.editingId,
                        nameField.text,
                        uriField.text,
                        extensionField.text,
                        notesField.text,
                        favoriteCheck.checked
                    )
                    root.close()
                }
            }
        }
    }

    ConfirmDialog {
        id: deleteContactConfirm
        objectName: "deleteContactConfirm"
        titleText: qsTr("Delete contact?")
        messageText: qsTr("Remove %1 from your contacts?").arg(nameField.text.trim() !== "" ? nameField.text.trim() : uriField.text.trim())
        confirmText: qsTr("Delete")
        destructive: true
        onConfirmed: {
            backend.deleteContact(root.editingId)
            root.close()
        }
    }
}
