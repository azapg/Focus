import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

FocusCard {
    id: section
    required property var formatter
    property bool editing: false
    readonly property var current: focusState.intention
    readonly property bool active: Boolean(current.title)
    readonly property bool expired: active && focusState.intentionSeconds === 0

    function startEditing() {
        editing = true
        titleField.forceActiveFocus()
    }

    function closeEditor() {
        editing = false
        titleField.clear()
        doneField.clear()
        minutes.value = 45
    }

    function submit() {
        if (submitButton.enabled && focusState.startIntention(titleField.text, minutes.value, doneField.text))
            closeEditor()
    }

    ColumnLayout {
        anchors.fill: parent
        spacing: 8

        RowLayout {
            Layout.fillWidth: true
            Label {
                text: qsTr("Intentions")
                color: palette.buttonText
                font.pixelSize: 12
                font.weight: Font.Medium
                Layout.fillWidth: true
            }
            ActionButton {
                objectName: "newIntention"
                visible: !section.active && !section.editing
                text: qsTr("New")
                Accessible.name: qsTr("Set intention")
                quiet: true
                onClicked: section.startEditing()
            }
        }

        Label {
            visible: !section.active && !section.editing && !focusState.intentionsToday.length
            text: qsTr("What are you on?")
            color: palette.buttonText
        }

        ColumnLayout {
            visible: section.active
            Layout.fillWidth: true
            spacing: 6

            RowLayout {
                Layout.fillWidth: true
                Layout.alignment: Qt.AlignTop
                spacing: 10
                Label {
                    text: section.active ? Qt.formatTime(new Date(section.current.start), "HH:mm") : ""
                    color: palette.buttonText
                    font.pixelSize: 11
                    Layout.alignment: Qt.AlignTop
                }
                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 3
                    Label {
                        objectName: "intentionTitle"
                        text: section.current.title || ""
                        textFormat: Text.PlainText
                        font.weight: Font.Medium
                        wrapMode: Text.Wrap
                        Layout.fillWidth: true
                    }
                    Label {
                        visible: text.length > 0
                        textFormat: Text.PlainText
                        text: section.current.doneWhen ? qsTr("Done when %1").arg(section.current.doneWhen) : ""
                        color: palette.buttonText
                        font.pixelSize: 11
                        wrapMode: Text.Wrap
                        Layout.fillWidth: true
                    }
                }
                Label {
                    text: section.expired ? qsTr("Time’s up")
                        : qsTr("%1 left").arg(section.formatter(focusState.intentionSeconds))
                    font.weight: Font.Medium
                    Layout.alignment: Qt.AlignTop
                }
            }

            ProgressBar {
                id: progress
                visible: !section.expired
                Layout.fillWidth: true
                Layout.maximumWidth: 320
                Layout.leftMargin: 39
                to: section.active ? Math.max(1, (section.current.end - section.current.start) / 1000) : 1
                value: to - focusState.intentionSeconds
                Accessible.name: qsTr("Intention time elapsed")
                background: Rectangle {
                    implicitHeight: 6
                    color: palette.button
                    radius: 2
                }
                contentItem: Item {
                    Rectangle {
                        width: parent.width * progress.visualPosition
                        height: parent.height
                        color: "#d4d4d8"
                        radius: 2
                    }
                }
            }

            Flow {
                Layout.fillWidth: true
                Layout.leftMargin: 39
                spacing: 6
                ActionButton {
                    text: qsTr("Done")
                    primary: true
                    onClicked: focusState.endIntention("done")
                }
                ActionButton {
                    visible: section.expired
                    text: qsTr("Partly")
                    onClicked: focusState.endIntention("partly")
                }
                ActionButton {
                    text: qsTr("10 more min")
                    onClicked: focusState.extendIntention()
                }
                ActionButton {
                    text: section.expired ? qsTr("No") : qsTr("End")
                    quiet: true
                    onClicked: focusState.endIntention("no")
                }
            }
        }

        ColumnLayout {
            visible: section.editing
            Layout.fillWidth: true
            spacing: 6
            Keys.onEscapePressed: section.closeEditor()

            FocusField {
                id: titleField
                objectName: "intentionInput"
                Layout.fillWidth: true
                placeholderText: qsTr("What are you working on?")
                Accessible.name: placeholderText
                maximumLength: 140
                onAccepted: section.submit()
            }
            FocusField {
                id: doneField
                objectName: "intentionDoneWhen"
                Layout.fillWidth: true
                placeholderText: qsTr("Done when…")
                Accessible.name: placeholderText
                maximumLength: 200
                onAccepted: section.submit()
            }
            RowLayout {
                Label { text: qsTr("Minutes"); color: palette.buttonText }
                SpinBox {
                    id: minutes
                    from: 1
                    to: 240
                    value: 45
                    editable: true
                    Accessible.name: qsTr("Minutes")
                }
            }
            RowLayout {
                ActionButton {
                    id: submitButton
                    objectName: "startIntention"
                    text: qsTr("Start")
                    primary: true
                    enabled: titleField.text.trim().length > 0
                    onClicked: section.submit()
                }
                ActionButton {
                    text: qsTr("Cancel")
                    quiet: true
                    onClicked: section.closeEditor()
                }
            }
        }

        Repeater {
            model: focusState.intentionsToday
            ColumnLayout {
                required property var modelData
                required property int index
                Layout.fillWidth: true
                spacing: 8

                Rectangle {
                    visible: section.active || section.editing || index > 0
                    Layout.fillWidth: true
                    height: 1
                    color: palette.midlight
                }
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 10
                    Label {
                        text: Qt.formatTime(new Date(modelData.start), "HH:mm")
                        color: palette.buttonText
                        font.pixelSize: 11
                        Layout.alignment: Qt.AlignTop
                    }
                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 3
                        Label {
                            text: modelData.title
                            textFormat: Text.PlainText
                            wrapMode: Text.Wrap
                            font.weight: Font.Medium
                            Layout.fillWidth: true
                        }
                        Label {
                            visible: Boolean(modelData.doneWhen)
                            text: qsTr("Done when %1").arg(modelData.doneWhen || "")
                            textFormat: Text.PlainText
                            color: palette.buttonText
                            font.pixelSize: 11
                            wrapMode: Text.Wrap
                            Layout.fillWidth: true
                        }
                    }
                    ColumnLayout {
                        spacing: 3
                        Layout.alignment: Qt.AlignTop
                        Label {
                            text: section.formatter(Math.max(0, (modelData.finished - modelData.start) / 1000))
                            font.weight: Font.Medium
                            Layout.alignment: Qt.AlignRight
                        }
                        Label {
                            text: modelData.outcome === "done" ? qsTr("Done")
                                : modelData.outcome === "partly" ? qsTr("Partly") : qsTr("Ended")
                            color: palette.buttonText
                            font.pixelSize: 11
                            Layout.alignment: Qt.AlignRight
                        }
                    }
                }
            }
        }
    }
}
