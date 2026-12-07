import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

FocusCard {
    id: section
    objectName: "screenTimeCard"
    required property var formatter

    ColumnLayout {
        anchors.fill: parent
        spacing: 8

        Label {
            text: qsTr("Screen time")
            color: palette.buttonText
            font.pixelSize: 12
            font.weight: Font.Medium
        }
        Label {
            visible: text.length > 0
            text: {
                switch (focusState.trackingState) {
                case "off": return qsTr("Screen time tracking is off.")
                case "away": return qsTr("Tracking resumes when you’re active.")
                case "unavailable": return qsTr("Tracking needs a compatible Hyprland session.")
                case "error": return qsTr("Screen time could not be saved.")
                default: return focusState.appsToday.length ? "" : qsTr("No activity yet today.")
                }
            }
            color: palette.buttonText
            Layout.fillWidth: true
            wrapMode: Text.Wrap
        }
        ActionButton {
            objectName: "enableTracking"
            visible: focusState.trackingState === "off"
            text: qsTr("Track screen time")
            onClicked: focusState.setTracking(true)
        }
        Repeater {
            model: focusState.appsToday
            ColumnLayout {
                required property var modelData
                required property int index
                Layout.fillWidth: true
                spacing: 7
                Rectangle {
                    visible: parent.index > 0
                    Layout.fillWidth: true
                    Layout.leftMargin: 32
                    height: 1
                    color: palette.midlight
                }
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 10
                    Rectangle {
                        width: 22
                        height: 22
                        radius: 6
                        color: palette.alternateBase
                        Label {
                            anchors.centerIn: parent
                            text: modelData.name.slice(0, 1).toUpperCase()
                            color: palette.buttonText
                            font.pixelSize: 11
                            font.weight: Font.DemiBold
                        }
                    }
                    Label {
                        text: modelData.name
                        textFormat: Text.PlainText
                        elide: Text.ElideRight
                        Layout.fillWidth: true
                        font.weight: Font.Medium
                    }
                    Label {
                        text: section.formatter(modelData.seconds)
                        font.weight: Font.DemiBold
                    }
                }
            }
        }

        Item { Layout.fillHeight: true }
    }
}
