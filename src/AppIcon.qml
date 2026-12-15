import QtQuick
import QtQuick.Shapes

// Crisp 24px-grid vector line icons rendered with QtQuick.Shapes so every icon
// scales sharply and follows the active Omarchy theme without emoji glyphs.
Item {
    id: icon

    required property string name
    property color color: theme.foreground

    implicitWidth: 18
    implicitHeight: 18

    readonly property var paths: ({
        "phone": "M4.5 6C4.5 5.2 5.1 4.5 5.9 4.5H8.2C8.8 4.5 9.4 4.9 9.6 5.5L10.5 8.3C10.7 8.9 10.5 9.5 10 9.9L8.4 11.1C9.4 13.1 10.9 14.6 12.9 15.6L14.1 14C14.5 13.5 15.1 13.3 15.7 13.5L18.5 14.4C19.1 14.6 19.5 15.2 19.5 15.8V18.1C19.5 18.9 18.8 19.5 18 19.5C10.5 19.5 4.5 13.5 4.5 6Z",
        "phone-off": "M3 3L21 21 M8.4 11.1C9.4 13.1 10.9 14.6 12.9 15.6L14.1 14C14.5 13.5 15.1 13.3 15.7 13.5L18.5 14.4C19.1 14.6 19.5 15.2 19.5 15.8V18.1C19.5 18.9 18.8 19.5 18 19.5C14.2 19.5 10.8 18 8.3 15.5 M4.8 8.3C4.6 7.5 4.5 6.8 4.5 6C4.5 5.2 5.1 4.5 5.9 4.5H8.2C8.8 4.5 9.4 4.9 9.6 5.5L10.5 8.3",
        "video": "M3.5 7.5A2 2 0 0 1 5.5 5.5H13.5A2 2 0 0 1 15.5 7.5V16.5A2 2 0 0 1 13.5 18.5H5.5A2 2 0 0 1 3.5 16.5Z M15.5 10L20.5 7V17L15.5 14",
        "video-off": "M3 3L21 21 M9.5 5.5H13.5A2 2 0 0 1 15.5 7.5V10.5 M15.5 15.5V16.5A2 2 0 0 1 13.5 18.5H5.5A2 2 0 0 1 3.5 16.5V7.5A2 2 0 0 1 5.2 5.5 M15.5 10L20.5 7V17L17.5 15.2",
        "mic": "M9 6A3 3 0 0 1 15 6V11A3 3 0 0 1 9 11Z M5.5 10.5A6.5 6.5 0 0 0 18.5 10.5 M12 17V21 M8.5 21H15.5",
        "mic-off": "M3 3L21 21 M9 9V11A3 3 0 0 0 14.1 13.1 M15 10V6A3 3 0 0 0 9.6 4.2 M5.5 10.5A6.5 6.5 0 0 0 16.3 15.4 M12 17V21 M8.5 21H15.5",
        "pause": "M8 5V19 M16 5V19",
        "play": "M7 5L19 12L7 19Z",
        "keypad": "M6 5A1 1 0 1 0 6 7A1 1 0 1 0 6 5 M12 5A1 1 0 1 0 12 7A1 1 0 1 0 12 5 M18 5A1 1 0 1 0 18 7A1 1 0 1 0 18 5 M6 11A1 1 0 1 0 6 13A1 1 0 1 0 6 11 M12 11A1 1 0 1 0 12 13A1 1 0 1 0 12 11 M18 11A1 1 0 1 0 18 13A1 1 0 1 0 18 11 M12 17A1 1 0 1 0 12 19A1 1 0 1 0 12 17",
        "transfer": "M4 8H19 M15 4L19 8L15 12 M20 16H5 M9 12L5 16L9 20",
        "message": "M20 5.5A1.5 1.5 0 0 0 18.5 4H5.5A1.5 1.5 0 0 0 4 5.5V15.5A1.5 1.5 0 0 0 5.5 17H9L12 20L15 17H18.5A1.5 1.5 0 0 0 20 15.5Z",
        "send": "M4 12L20 4L14.5 20L11.5 13.5Z M11.5 13.5L20 4",
        "search": "M10.5 4.5A6 6 0 1 0 10.5 16.5A6 6 0 1 0 10.5 4.5 M15 15L19.5 19.5",
        "sliders": "M4 7H8 M12 7H20 M10 5A2 2 0 1 0 10 9A2 2 0 1 0 10 5 M4 12H13 M17 12H20 M15 10A2 2 0 1 0 15 14A2 2 0 1 0 15 10 M4 17H9 M13 17H20 M11 15A2 2 0 1 0 11 19A2 2 0 1 0 11 15",
        "settings": "M4 7H8 M12 7H20 M10 5A2 2 0 1 0 10 9A2 2 0 1 0 10 5 M4 12H13 M17 12H20 M15 10A2 2 0 1 0 15 14A2 2 0 1 0 15 10 M4 17H9 M13 17H20 M11 15A2 2 0 1 0 11 19A2 2 0 1 0 11 15",
        "account": "M12 4.5A3.5 3.5 0 1 0 12 11.5A3.5 3.5 0 1 0 12 4.5 M4.5 19.5C4.5 16.2 7.6 14.2 12 14.2C16.4 14.2 19.5 16.2 19.5 19.5",
        "users": "M9 5A3 3 0 1 0 9 11A3 3 0 1 0 9 5 M3 19.5C3 16.5 5.5 14.8 9 14.8C12.5 14.8 15 16.5 15 19.5 M15.5 5.5A2.8 2.8 0 0 1 15.5 10.8 M17.5 15C19.6 15.6 21 17.2 21 19.5",
        "keyboard": "M3.5 6.5H20.5V17.5H3.5Z M7 10H7.5 M10.5 10H11 M14 10H14.5 M17 10H17.5 M8 14H16",
        "backspace": "M9 6H19A1.5 1.5 0 0 1 20.5 7.5V16.5A1.5 1.5 0 0 1 19 18H9L3.5 12Z M11.5 9.5L16.5 14.5 M16.5 9.5L11.5 14.5",
        "plus": "M12 5V19 M5 12H19",
        "edit": "M5 18.5H9L19 8.5A2 2 0 0 0 16.2 5.7L6.2 15.7Z",
        "trash": "M5 7H19 M9 7V4.5H15V7 M7 7L8 19.5H16L17 7",
        "close": "M6.5 6.5L17.5 17.5 M17.5 6.5L6.5 17.5",
        "call-in": "M17 7L7 17 M7 10V17H14",
        "call-out": "M7 17L17 7 M10 7H17V14",
        "star": "M12 4L14.4 8.9L19.8 9.7L15.9 13.5L16.8 18.9L12 16.3L7.2 18.9L8.1 13.5L4.2 9.7L9.6 8.9Z",
        "clock": "M12 4A8 8 0 1 0 12 20A8 8 0 1 0 12 4 M12 7.5V12L15 13.8",
        "alert": "M12 4L21 19.5H3Z M12 10V14 M12 17V17.3",
        "arrow-left": "M19 12H5 M11 6L5 12L11 18",
        "chevron-down": "M6 9L12 15L18 9",
        "chevron-up": "M6 15L12 9L18 15",
        "check": "M5 12.5L10 17.5L19 7",
        "power": "M12 3V12 M7.2 6.2A7.5 7.5 0 1 0 16.8 6.2",
        "speaker": "M4.5 9.5H8.5L13.5 5.5V18.5L8.5 14.5H4.5Z M16.5 9A4.5 4.5 0 0 1 16.5 15 M19 6.5A8 8 0 0 1 19 17.5"
    })

    Shape {
        width: 24
        height: 24
        anchors.centerIn: parent
        scale: Math.min(icon.width, icon.height) / 24
        antialiasing: true
        preferredRendererType: Shape.CurveRenderer

        ShapePath {
            fillColor: "transparent"
            strokeColor: icon.color
            strokeWidth: 1.8
            capStyle: ShapePath.RoundCap
            joinStyle: ShapePath.RoundJoin
            PathSvg { path: icon.paths[icon.name] || "" }
        }
    }
}
