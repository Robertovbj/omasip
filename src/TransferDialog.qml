import QtQuick
import QtQuick.Controls
import QtQuick.Controls.Material
import QtQuick.Layouts

Dialog {
    id: root
    anchors.centerIn: Overlay.overlay
    modal: true
    focus: true
    title: qsTr("Transfer Call")
    standardButtons: Dialog.Cancel

    Material.theme: theme.light ? Material.Light : Material.Dark
    Material.accent: theme.accent
    Material.background: theme.background
    Material.foreground: theme.foreground

    readonly property bool rightToLeft: Qt.application.layoutDirection === Qt.RightToLeft

    onOpened: {
        targetField.text = ""
        targetField.forceActiveFocus()
    }

    background: Rectangle {
        color: theme.background
        border.color: theme.colors.muted || theme.foreground
        border.width: 1
        radius: theme.radius
    }

    contentItem: ColumnLayout {
        implicitWidth: 360
        spacing: 12
        LayoutMirroring.enabled: root.rightToLeft
        LayoutMirroring.childrenInherit: true

        TextField {
            id: targetField
            Layout.fillWidth: true
            placeholderText: qsTr("Extension or SIP URI")
            Material.roundedScale: theme.radius
            onAccepted: {
                if (text.trim() !== "") {
                    backend.blindTransfer(text)
                    root.close()
                }
            }
        }

        RowLayout {
            Layout.fillWidth: true
            Item { Layout.fillWidth: true }
            Button {
                highlighted: true
                enabled: targetField.text.trim() !== ""
                Material.roundedScale: theme.radius
                contentItem: Label {
                    text: qsTr("Transfer")
                    color: parent.enabled ? theme.accentForeground : (theme.colors.muted || theme.foreground)
                    horizontalAlignment: Text.AlignHCenter
                    verticalAlignment: Text.AlignVCenter
                }
                onClicked: {
                    backend.blindTransfer(targetField.text)
                    root.close()
                }
            }
        }
    }
}
