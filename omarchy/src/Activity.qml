import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

ColumnLayout {
    id: section
    property bool weekView: false
    required property var formatter
    spacing: 8

    Label {
        text: qsTr("Screen time")
        color: palette.placeholderText
        font.pixelSize: 13
        font.weight: Font.Medium
    }
    Label {
        objectName: "screenTimeTotal"
        text: section.formatter(section.weekView
            ? focusState.week.reduce((total, day) => total + day.seconds, 0) : focusState.activeSeconds)
        font.pixelSize: 30
        font.weight: Font.DemiBold
    }
    Label {
        visible: text.length > 0
        text: {
            switch (focusState.trackingState) {
            case "off": return qsTr("Screen time tracking is off.")
            case "away": return qsTr("Tracking resumes when you’re active.")
            case "unavailable": return qsTr("Tracking needs a compatible Hyprland session.")
            case "error": return qsTr("Screen time could not be saved.")
            default: return !section.weekView && !focusState.appsToday.length ? qsTr("No activity yet today.") : ""
            }
        }
        color: palette.placeholderText
        Layout.fillWidth: true
        wrapMode: Text.Wrap
    }
    ActionButton {
        objectName: "enableTracking"
        visible: focusState.trackingState === "off"
        text: qsTr("Track screen time")
        onClicked: focusState.setTracking(true)
    }
    ColumnLayout {
        visible: !section.weekView && focusState.appsToday.length > 0
        Layout.fillWidth: true
        Layout.topMargin: 8
        spacing: 9
        Repeater {
            model: section.weekView ? [] : focusState.appsToday
            RowLayout {
                required property var modelData
                Layout.fillWidth: true
                Label {
                    text: modelData.name
                    textFormat: Text.PlainText
                    elide: Text.ElideRight
                    Layout.fillWidth: true
                    Layout.preferredWidth: 110
                }
                Rectangle {
                    Layout.fillWidth: true
                    Layout.preferredWidth: 130
                    Layout.minimumWidth: 25
                    height: 4
                    radius: 2
                    color: palette.alternateBase
                    Rectangle {
                        width: parent.width * modelData.share
                        height: parent.height
                        radius: parent.radius
                        color: palette.windowText
                    }
                }
                Label {
                    text: section.formatter(modelData.seconds)
                    color: palette.placeholderText
                    horizontalAlignment: Text.AlignRight
                    Layout.minimumWidth: 58
                }
            }
        }
    }
    ColumnLayout {
        visible: section.weekView
        Layout.fillWidth: true
        Layout.topMargin: 8
        spacing: 9
        Repeater {
            model: section.weekView ? focusState.week : []
            RowLayout {
                required property var modelData
                Layout.fillWidth: true
                property int longest: Math.max(1, ...focusState.week.map(day => day.seconds))
                Label {
                    text: Qt.formatDate(modelData.date, "ddd")
                    Layout.minimumWidth: 36
                }
                Rectangle {
                    Layout.fillWidth: true
                    height: 4
                    radius: 2
                    color: palette.alternateBase
                    Rectangle {
                        width: parent.width * modelData.seconds / longest
                        height: parent.height
                        radius: parent.radius
                        color: palette.windowText
                    }
                }
                Label {
                    text: section.formatter(modelData.seconds)
                    color: palette.placeholderText
                    horizontalAlignment: Text.AlignRight
                    Layout.minimumWidth: 58
                }
            }
        }
    }
    ColumnLayout {
        visible: !section.weekView && focusState.intentionsToday.length > 0
        Layout.fillWidth: true
        Layout.topMargin: 15
        spacing: 9
        Label {
            text: qsTr("Intentions")
            color: palette.placeholderText
            font.weight: Font.Medium
        }
        Repeater {
            model: section.weekView ? [] : focusState.intentionsToday
            RowLayout {
                required property var modelData
                Layout.fillWidth: true
                Label {
                    text: modelData.title
                    textFormat: Text.PlainText
                    wrapMode: Text.Wrap
                    Layout.fillWidth: true
                }
                Label {
                    text: modelData.outcome === "done" ? qsTr("Done")
                        : modelData.outcome === "partly" ? qsTr("Partly") : qsTr("Ended")
                    color: palette.placeholderText
                }
            }
        }
    }
    ColumnLayout {
        visible: !section.weekView && focusState.pausesToday.length > 0
        Layout.fillWidth: true
        Layout.topMargin: 15
        spacing: 9
        Label {
            text: qsTr("DNS pauses")
            color: palette.placeholderText
            font.weight: Font.Medium
        }
        Repeater {
            model: section.weekView ? [] : focusState.pausesToday
            RowLayout {
                required property var modelData
                Layout.fillWidth: true
                Label {
                    text: modelData.reason
                    textFormat: Text.PlainText
                    wrapMode: Text.Wrap
                    Layout.fillWidth: true
                }
                Label {
                    text: qsTr("%1m requested").arg(modelData.minutes)
                    color: palette.placeholderText
                }
            }
        }
    }
}
