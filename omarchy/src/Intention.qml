import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

ColumnLayout {
    id: section
    spacing: 9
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

    Label {
        text: qsTr("Intention")
        color: palette.placeholderText
        font.pixelSize: 13
        font.weight: Font.Medium
    }
    Label {
        visible: !section.editing || section.active
        objectName: "intentionTitle"
        text: section.active ? section.current.title : qsTr("What are you on?")
        textFormat: Text.PlainText
        font.pixelSize: 25
        font.weight: Font.DemiBold
        wrapMode: Text.Wrap
        Layout.fillWidth: true
    }
    Label {
        visible: section.active && text.length > 0
        textFormat: Text.PlainText
        text: section.current.doneWhen ? qsTr("Done when %1").arg(section.current.doneWhen) : ""
        color: palette.placeholderText
        wrapMode: Text.Wrap
        Layout.fillWidth: true
    }
    Label {
        visible: section.active
        text: section.expired ? qsTr("Time’s up. How did it go?")
            : qsTr("%1 min left").arg(Math.ceil(focusState.intentionSeconds / 60))
        color: palette.placeholderText
    }
    Flow {
        visible: section.active
        Layout.fillWidth: true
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
            onClicked: focusState.endIntention("no")
        }
    }
    ActionButton {
        objectName: "newIntention"
        visible: !section.active && !section.editing
        text: qsTr("Set intention")
        primary: true
        onClicked: section.startEditing()
    }

    ColumnLayout {
        visible: section.editing
        Layout.fillWidth: true
        spacing: 6
        Keys.onEscapePressed: section.closeEditor()

        TextField {
            id: titleField
            objectName: "intentionInput"
            Layout.fillWidth: true
            placeholderText: qsTr("What are you working on?")
            Accessible.name: placeholderText
            maximumLength: 140
            onAccepted: section.submit()
        }
        TextField {
            id: doneField
            objectName: "intentionDoneWhen"
            Layout.fillWidth: true
            placeholderText: qsTr("Done when…")
            Accessible.name: placeholderText
            maximumLength: 200
            onAccepted: section.submit()
        }
        RowLayout {
            Label { text: qsTr("Minutes") }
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
                onClicked: section.closeEditor()
            }
        }
    }
}
