import QtQuick
import QtQuick.Controls
import QtQuick.Controls.Material
import QtQuick.Layouts

// Confirmation modal with dark scrim. Escape or clicking outside cancels safely.
Popup {
    id: root
    anchors.centerIn: Overlay.overlay
    width: Math.min(420, Overlay.overlay ? Overlay.overlay.width - 24 : 420)
    modal: true
    focus: true
    padding: width < 400 ? 16 : 24
    closePolicy: Popup.CloseOnEscape | Popup.CloseOnPressOutside

    Material.theme: theme.light ? Material.Light : Material.Dark
    Material.accent: theme.accent
    Material.background: theme.background
    Material.foreground: theme.foreground

    property string titleText: ""
    property string messageText: ""
    property string confirmText: ""
    property bool destructive: true

    signal confirmed()

    readonly property bool rightToLeft: Qt.application.layoutDirection === Qt.RightToLeft
    readonly property color hairline: Qt.rgba(theme.foreground.r, theme.foreground.g, theme.foreground.b, theme.light ? 0.12 : 0.11)
    readonly property color mutedText: theme.colors.muted || Qt.rgba(theme.foreground.r, theme.foreground.g, theme.foreground.b, 0.65)

    onOpened: cancelBtn.forceActiveFocus()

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
        implicitWidth: 380
        spacing: 14
        LayoutMirroring.enabled: root.rightToLeft
        LayoutMirroring.childrenInherit: true

        RowLayout {
            Layout.fillWidth: true
            spacing: 10
            AppIcon {
                Layout.preferredWidth: 18
                Layout.preferredHeight: 18
                name: "alert"
                color: root.destructive ? (theme.colors.red || "#E53935") : theme.accent
            }
            Label {
                text: root.titleText
                font.pixelSize: 16
                font.weight: Font.DemiBold
                Layout.fillWidth: true
            }
            IconButton {
                iconName: "close"
                iconSize: 15
                onClicked: root.close()
            }
        }

        Label {
            text: root.messageText
            font.pixelSize: 13
            color: root.mutedText
            wrapMode: Text.Wrap
            Layout.fillWidth: true
        }

        Rectangle {
            Layout.fillWidth: true
            Layout.preferredHeight: 1
            color: root.hairline
        }

        RowLayout {
            Layout.fillWidth: true
            spacing: 10
            Item { Layout.fillWidth: true }
            AppButton {
                id: cancelBtn
                ghost: true
                implicitHeight: 36
                text: qsTr("Cancel")
                KeyNavigation.left: confirmBtn
                KeyNavigation.right: confirmBtn
                Keys.onReturnPressed: event => { root.close(); event.accepted = true }
                Keys.onEnterPressed: event => { root.close(); event.accepted = true }
                onClicked: root.close()
            }
            AppButton {
                id: confirmBtn
                objectName: "confirmActionButton"
                danger: root.destructive
                primary: !root.destructive
                implicitHeight: 36
                text: root.confirmText
                KeyNavigation.left: cancelBtn
                KeyNavigation.right: cancelBtn
                Keys.onReturnPressed: event => { root.close(); root.confirmed(); event.accepted = true }
                Keys.onEnterPressed: event => { root.close(); root.confirmed(); event.accepted = true }
                onClicked: {
                    root.close()
                    root.confirmed()
                }
            }
        }
    }
}
