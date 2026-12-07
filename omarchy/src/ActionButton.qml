import QtQuick
import QtQuick.Controls

Button {
    id: action
    property bool primary: false
    property bool selected: false
    implicitHeight: 36
    topInset: 0
    bottomInset: 0
    leftInset: 0
    rightInset: 0
    leftPadding: 12
    rightPadding: 12
    hoverEnabled: true
    font.pixelSize: 13

    contentItem: Text {
        text: action.text
        color: action.primary ? palette.window : palette.windowText
        opacity: action.enabled ? 1 : 0.55
        font: action.font
        horizontalAlignment: Text.AlignHCenter
        verticalAlignment: Text.AlignVCenter
    }
    background: Rectangle {
        radius: Math.min(8, appearance.radius)
        color: action.primary ? (action.enabled ? palette.windowText : palette.mid)
            : action.selected || action.down || action.hovered ? palette.alternateBase : "transparent"
        border.width: action.visualFocus ? 2 : action.primary ? 0 : 1
        border.color: action.visualFocus ? palette.highlight : palette.mid
    }
}
