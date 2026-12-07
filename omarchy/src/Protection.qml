import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

FocusCard {
    id: section
    required property color breachColor
    property int minutes: 0
    readonly property string status: focusState.dnsState
    readonly property bool paused: status === "paused"
    readonly property bool available: status === "protected"
    readonly property bool broken: ["restoring", "unverified"].includes(status)

    function label() {
        switch (status) {
        case "protected": return qsTr("NextDNS verified")
        case "paused": {
            const min = Math.floor(focusState.pauseSeconds / 60)
            const sec = focusState.pauseSeconds % 60
            return qsTr("Paused · %1:%2 left").arg(min).arg(String(sec).padStart(2, "0"))
        }
        case "restoring": return qsTr("Restoring NextDNS…")
        case "checking": return qsTr("Checking NextDNS…")
        case "setup": return qsTr("NextDNS CLI setup required")
        default: return qsTr("NextDNS could not be verified")
        }
    }

    ColumnLayout {
        anchors.fill: parent
        spacing: 8

        Label {
            text: qsTr("Pauses")
            color: palette.buttonText
            font.pixelSize: 12
            font.weight: Font.Medium
        }
        Label {
            objectName: "dnsStatus"
            text: section.label()
            color: section.broken ? section.breachColor : palette.windowText
            font.weight: Font.Medium
            wrapMode: Text.Wrap
            Layout.fillWidth: true
        }
        Flow {
            visible: section.available && !section.minutes
            Layout.fillWidth: true
            spacing: 6
            Repeater {
                model: [1, 5, 10, 30]
                ActionButton {
                    required property int modelData
                    objectName: "pauseFor" + modelData
                    text: qsTr("%1m").arg(modelData)
                    Accessible.name: qsTr("Pause for %1 minutes").arg(modelData)
                    onClicked: {
                        section.minutes = modelData
                        reason.forceActiveFocus()
                    }
                }
            }
        }
        ColumnLayout {
            visible: section.available && section.minutes > 0
            Layout.fillWidth: true
            Keys.onEscapePressed: {
                section.minutes = 0
                reason.clear()
            }
            FocusField {
                id: reason
                objectName: "pauseReason"
                Layout.fillWidth: true
                placeholderText: qsTr("Why pause?")
                Accessible.name: placeholderText
                maximumLength: 200
                enabled: !focusState.dnsPending
                onAccepted: {
                    if (pause.enabled)
                        focusState.pauseDns(section.minutes, text)
                }
            }
            Flow {
                Layout.fillWidth: true
                spacing: 6
                ActionButton {
                    id: pause
                    objectName: "confirmPause"
                    text: focusState.dnsPending ? qsTr("Waiting…") : qsTr("Pause %1m").arg(section.minutes)
                    primary: true
                    enabled: !focusState.dnsPending && reason.text.trim().length > 0
                    onClicked: focusState.pauseDns(section.minutes, reason.text)
                }
                ActionButton {
                    text: qsTr("Cancel")
                    quiet: true
                    enabled: !focusState.dnsPending
                    onClicked: {
                        section.minutes = 0
                        reason.clear()
                    }
                }
            }
        }
        ActionButton {
            objectName: "resumeDns"
            visible: section.paused || section.status === "restoring"
            text: qsTr("Turn DNS on")
            primary: true
            enabled: !focusState.dnsPending
            onClicked: focusState.resumeDns()
        }
        ActionButton {
            visible: section.status === "setup" || section.status === "unverified"
            text: qsTr("Check again")
            onClicked: focusState.refreshDns()
        }
        Repeater {
            model: focusState.pausesToday
            ColumnLayout {
                required property var modelData
                Layout.fillWidth: true
                spacing: 8

                Rectangle {
                    Layout.fillWidth: true
                    height: 1
                    color: palette.midlight
                }
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 9
                    Label {
                        text: Qt.formatTime(new Date(modelData.start), "HH:mm")
                        color: palette.buttonText
                        font.pixelSize: 11
                        Layout.alignment: Qt.AlignTop
                    }
                    Label {
                        text: modelData.reason
                        textFormat: Text.PlainText
                        wrapMode: Text.Wrap
                        Layout.fillWidth: true
                    }
                    Label {
                        text: qsTr("%1m requested").arg(modelData.minutes)
                        color: palette.buttonText
                        font.pixelSize: 11
                        Layout.alignment: Qt.AlignTop
                    }
                }
            }
        }
        Item { Layout.fillHeight: true }
    }

    onStatusChanged: {
        if (paused) {
            minutes = 0
            reason.clear()
        }
    }
}
