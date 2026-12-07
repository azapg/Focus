import QtQuick
import QtQuick.Controls

TextField {
    id: field
    implicitHeight: 32
    leftPadding: 10
    rightPadding: 10
    selectByMouse: true
    font.pixelSize: 12
    background: Rectangle {
        color: field.palette.alternateBase
        radius: 7
        border.color: field.activeFocus ? field.palette.highlight : field.palette.mid
    }
}
