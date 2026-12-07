import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

ColumnLayout {
    id: summary
    required property var formatter
    readonly property var apps: focusState.appsToday
    readonly property var tones: ["#d4d4d8", "#a1a1aa", "#71717a", "#52525b"]
    readonly property real otherShare: Math.max(0, 1 - apps.slice(0, 3).reduce((sum, app) => sum + app.share, 0))
    spacing: 8

    RowLayout {
        Layout.alignment: Qt.AlignLeft
        spacing: 9
        Label {
            objectName: "screenTimeTotal"
            text: summary.formatter(focusState.activeSeconds)
            font.pixelSize: 28
            font.weight: Font.DemiBold
            Layout.alignment: Qt.AlignBaseline
        }
        Label {
            text: qsTr("on screens")
            color: palette.buttonText
            Layout.alignment: Qt.AlignBaseline
        }
    }

    Rectangle {
        Layout.fillWidth: true
        Layout.preferredHeight: 10
        color: palette.alternateBase
        radius: 5

        Row {
            id: bar
            anchors.fill: parent
            spacing: 2
            readonly property int segments: Math.min(summary.apps.length, 4)
            readonly property real span: width - spacing * Math.max(0, segments - 1)

            Repeater {
                model: bar.segments
                Rectangle {
                    required property int index
                    width: bar.span * (index < 3 ? summary.apps[index].share : summary.otherShare)
                    height: bar.height
                    radius: 3
                    color: summary.tones[index]
                }
            }
        }
    }

    Flow {
        visible: summary.apps.length > 0
        Layout.fillWidth: true
        spacing: 10
        Repeater {
            model: Math.min(summary.apps.length, 4)
            RowLayout {
                required property int index
                spacing: 5
                Rectangle {
                    width: 7
                    height: 7
                    radius: 2
                    color: summary.tones[parent.index]
                }
                Label {
                    text: parent.index === 3 ? qsTr("+%n more", "", summary.apps.length - 3)
                        : qsTr("%1 %2").arg(summary.apps[parent.index].name).arg(summary.formatter(summary.apps[parent.index].seconds))
                    color: palette.buttonText
                    textFormat: Text.PlainText
                    font.pixelSize: 11
                    Layout.maximumWidth: Math.min(220, summary.width - 12)
                    elide: Text.ElideRight
                }
            }
        }
    }
}
