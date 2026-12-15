import QtQuick
import QtQuick.Controls
import QtQuick.Controls.Material
import QtQuick.Layouts

Dialog {
    id: root
    anchors.centerIn: Overlay.overlay
    modal: true
    focus: true
    title: editingId > 0 ? qsTr("Edit Contact") : qsTr("New Contact")
    standardButtons: Dialog.Cancel

    Material.theme: theme.light ? Material.Light : Material.Dark
    Material.accent: theme.accent
    Material.background: theme.background
    Material.foreground: theme.foreground

    readonly property bool rightToLeft: Qt.application.layoutDirection === Qt.RightToLeft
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

    onOpened: nameField.forceActiveFocus()

    background: Rectangle {
        color: theme.background
        border.color: theme.colors.muted || theme.foreground
        border.width: 1
        radius: theme.radius
    }

    contentItem: ColumnLayout {
        implicitWidth: 380
        spacing: 10
        LayoutMirroring.enabled: root.rightToLeft
        LayoutMirroring.childrenInherit: true

        TextField {
            id: nameField
            objectName: "contactNameField"
            Layout.fillWidth: true
            placeholderText: qsTr("Name")
            Material.roundedScale: theme.radius
        }
        TextField {
            id: uriField
            objectName: "contactUriField"
            Layout.fillWidth: true
            placeholderText: qsTr("SIP URI or extension (e.g. 1002)")
            Material.roundedScale: theme.radius
        }
        TextField {
            id: extensionField
            Layout.fillWidth: true
            placeholderText: qsTr("Short extension (optional)")
            Material.roundedScale: theme.radius
        }
        TextField {
            id: notesField
            Layout.fillWidth: true
            placeholderText: qsTr("Notes (optional)")
            Material.roundedScale: theme.radius
        }
        RowLayout {
            Layout.fillWidth: true
            CheckBox {
                id: favoriteCheck
                text: qsTr("Favorite")
                Layout.fillWidth: true
            }
            Button {
                objectName: "saveContactButton"
                highlighted: true
                enabled: uriField.text.trim() !== ""
                Material.roundedScale: theme.radius
                contentItem: Label {
                    text: qsTr("Save")
                    color: parent.enabled ? theme.accentForeground : (theme.colors.muted || theme.foreground)
                    horizontalAlignment: Text.AlignHCenter
                    verticalAlignment: Text.AlignVCenter
                }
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
}
