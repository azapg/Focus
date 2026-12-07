import QtQuick
import QtQuick.Controls

Button {
    id: action
    property bool primary: false
    property bool selected: false
    property bool quiet: false

    implicitWidth: Math.max(28, implicitContentWidth + leftPadding + rightPadding)
    implicitHeight: 28
    leftPadding: 9
    rightPadding: 9
    hoverEnabled: true
    font.pixelSize: 12
    font.weight: selected || primary ? Font.Medium : Font.Normal

    contentItem: Text {
        text: action.text
        color: action.quiet && !action.hovered && !action.selected ? action.palette.buttonText : action.palette.windowText
        opacity: action.enabled ? 1 : 0.5
        font: action.font
        elide: Text.ElideRight
        horizontalAlignment: Text.AlignHCenter
        verticalAlignment: Text.AlignVCenter
    }
    background: Rectangle {
        radius: height / 2
        color: action.down || action.primary || action.selected ? action.palette.button
            : action.hovered ? action.palette.alternateBase : "transparent"
        border.color: action.visualFocus ? action.palette.highlight
            : action.quiet || action.primary || action.selected ? "transparent" : action.palette.mid
    }
}
