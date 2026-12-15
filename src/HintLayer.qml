import QtQuick
import QtQuick.Controls

// Vimium-style link hints (F): labels every clickable control on screen;
// typing a label clicks it or focuses a text field. Escape cancels.
Item {
    id: overlay
    objectName: "hintLayer"

    required property Window hostWindow
    property var targets: []
    property string typed: ""
    property Item focusBefore: null

    anchors.fill: parent
    z: 1000
    visible: false

    function start() {
        const found = linkHints.targets(hostWindow)
        if (found.length === 0)
            return
        const labels = linkHints.labels(found.length)
        targets = found.map((target, i) => ({ item: target.item, x: target.x, y: target.y, label: labels[i] }))
        typed = ""
        focusBefore = hostWindow.activeFocusItem
        visible = true
        catcher.forceActiveFocus()
    }

    function stop() {
        if (!visible)
            return
        visible = false
        catcher.focus = false
        targets = []
        typed = ""
        if (focusBefore)
            focusBefore.forceActiveFocus()
        focusBefore = null
    }

    function type(letter) {
        const next = typed + letter
        const matches = targets.filter(target => target.label.startsWith(next))
        if (matches.length === 0)
            return
        typed = next
        if (matches.length === 1 && matches[0].label === next) {
            const targetItem = matches[0].item
            stop()
            linkHints.click(targetItem)
        }
    }

    Item {
        id: catcher
        enabled: overlay.visible
        Keys.onShortcutOverride: event => event.accepted = overlay.visible
        Keys.onPressed: event => {
            event.accepted = true
            if (event.key === Qt.Key_Escape)
                overlay.stop()
            else if (event.key === Qt.Key_Backspace)
                overlay.typed = overlay.typed.slice(0, -1)
            else if (event.text.length === 1 && !(event.modifiers & (Qt.ControlModifier | Qt.AltModifier)))
                overlay.type(event.text.toLowerCase())
        }
        onActiveFocusChanged: if (!activeFocus && overlay.visible) overlay.stop()
    }

    Repeater {
        model: overlay.targets
        delegate: Rectangle {
            required property var modelData
            readonly property bool matches: modelData.label.startsWith(overlay.typed)
            visible: matches
            x: Math.max(0, Math.min(modelData.x, overlay.width - width))
            y: Math.max(0, Math.min(modelData.y, overlay.height - height))
            width: hint.implicitWidth + 8
            height: hint.implicitHeight + 2
            radius: Math.min(3, theme.radius + 1)
            color: theme.accent
            border.color: Qt.darker(theme.accent, 1.4)
            border.width: 1

            Label {
                id: hint
                anchors.centerIn: parent
                textFormat: Text.StyledText
                text: "<font color='" + Qt.darker(theme.accent, 2.2) + "'>" + overlay.typed.toUpperCase() + "</font>"
                      + parent.modelData.label.slice(overlay.typed.length).toUpperCase()
                color: theme.accentForeground
                font.family: "monospace"
                font.pixelSize: 11
                font.weight: Font.Bold
            }
        }
    }
}
