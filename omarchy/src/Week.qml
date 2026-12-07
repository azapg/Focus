import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

FocusCard {
    id: week
    required property var formatter
    readonly property int longest: Math.max(1, ...focusState.week.map(day => day.seconds))
    readonly property int total: focusState.week.reduce((sum, day) => sum + day.seconds, 0)

    ColumnLayout {
        anchors.fill: parent
        spacing: 12

        RowLayout {
            Label {
                text: qsTr("Last 7 days")
                color: palette.buttonText
                font.pixelSize: 12
                font.weight: Font.Medium
                Layout.fillWidth: true
            }
            Label {
                objectName: "weekTotal"
                text: qsTr("%1 total").arg(week.formatter(week.total))
                color: palette.buttonText
                font.pixelSize: 11
            }
            Label {
                text: qsTr("%1 avg").arg(week.formatter(week.total / 7))
                color: palette.buttonText
                font.pixelSize: 11
            }
        }

        RowLayout {
            Layout.fillWidth: true
            spacing: 4
            Repeater {
                model: focusState.week
                ColumnLayout {
                    required property var modelData
                    required property int index
                    Layout.fillWidth: true
                    Layout.preferredWidth: 1
                    spacing: 5
                    Accessible.name: qsTr("%1, %2").arg(Qt.locale().toString(modelData.date, Locale.LongFormat))
                        .arg(week.formatter(modelData.seconds))
                    Label {
                        text: week.formatter(modelData.seconds)
                        color: palette.buttonText
                        font.pixelSize: 11
                        Layout.fillWidth: true
                        horizontalAlignment: Text.AlignHCenter
                        elide: Text.ElideRight
                    }
                    Item {
                        Layout.fillWidth: true
                        Layout.preferredHeight: 88
                        Rectangle {
                            anchors.horizontalCenter: parent.horizontalCenter
                            anchors.bottom: parent.bottom
                            width: Math.min(26, parent.width)
                            height: Math.max(2, parent.height * modelData.seconds / week.longest)
                            color: index === 6 ? "#a1a1aa" : "#3f3f46"
                            radius: 3
                        }
                    }
                    Label {
                        text: Qt.formatDate(modelData.date, "ddd")
                        color: index === 6 ? palette.windowText : palette.buttonText
                        font.pixelSize: 11
                        Layout.fillWidth: true
                        horizontalAlignment: Text.AlignHCenter
                        elide: Text.ElideRight
                    }
                }
            }
        }
    }
}
