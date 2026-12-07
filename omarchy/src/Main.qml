import QtQuick
import QtQuick.Controls
import QtQuick.Controls.Material
import QtQuick.Layouts

ApplicationWindow {
    id: window
    title: qsTr("Focus")
    width: 800
    height: 660
    minimumWidth: 250
    minimumHeight: 250
    flags: Qt.Window | Qt.FramelessWindowHint
    color: appearance.background
    property bool wide: width >= 700
    property bool showingWeek: false
    property bool dark: appearance.background.hslLightness < 0.5
    property color warningColor: dark ? "#f5a623" : "#874400"
    property color breachColor: dark ? "#ff7474" : "#ab2424"
    property int inset: width >= 400 ? 24 : 14
    Material.theme: dark ? Material.Dark : Material.Light
    Material.accent: appearance.foreground
    Material.roundedScale: appearance.radius
    palette.window: appearance.background
    palette.windowText: appearance.foreground
    palette.text: appearance.foreground
    palette.base: dark ? "#141414" : "#f7f7f7"
    palette.alternateBase: dark ? "#252525" : "#e8e8e8"
    palette.mid: dark ? "#404040" : "#ccc"
    palette.placeholderText: dark ? "#a3a3a3" : "#555"
    palette.highlight: dark ? "#bdbdbd" : "#5a5a5a"
    font.family: geist.status === FontLoader.Ready ? geist.name : "sans-serif"

    FontLoader { id: geist; source: "qrc:/Geist.woff2" }

    function duration(seconds) {
        if (seconds > 0 && seconds < 60)
            return qsTr("<1m")
        const mins = Math.floor(seconds / 60)
        const hours = Math.floor(mins / 60)
        return hours ? qsTr("%1h %2m").arg(hours).arg(mins % 60) : qsTr("%1m").arg(mins)
    }

    function editIntention() {
        showingWeek = false
        scroll.contentY = 0
        if (!focusState.intention.title)
            intention.startEditing()
    }

    onShowingWeekChanged: scroll.contentY = 0
    Shortcut { sequence: "Ctrl+1"; onActivated: window.showingWeek = false }
    Shortcut { sequence: "Ctrl+2"; onActivated: window.showingWeek = true }
    Shortcut { sequence: "Ctrl+N"; onActivated: window.editIntention() }
    Shortcut { sequence: "Ctrl+W"; onActivated: window.close() }
    Shortcut { sequences: [StandardKey.Quit]; onActivated: Qt.quit() }
    Shortcut { sequence: "?"; onActivated: help.open() }

    header: Pane {
        padding: window.inset
        topPadding: 12
        bottomPadding: 12
        background: Rectangle { color: window.color }
        RowLayout {
            anchors.fill: parent
            spacing: 7
            Image {
                source: "qrc:/icon.svg"
                sourceSize: Qt.size(24, 24)
                Layout.preferredWidth: 24
                Layout.preferredHeight: 24
            }
            Label {
                text: qsTr("Focus")
                font.pixelSize: 16
                font.weight: Font.DemiBold
                Layout.fillWidth: true
            }
            ActionButton {
                objectName: "todayTab"
                text: qsTr("Today")
                selected: !window.showingWeek
                Accessible.description: selected ? qsTr("Selected") : ""
                onClicked: window.showingWeek = false
            }
            ActionButton {
                objectName: "weekTab"
                text: qsTr("Week")
                selected: window.showingWeek
                Accessible.description: selected ? qsTr("Selected") : ""
                onClicked: window.showingWeek = true
            }
            ActionButton {
                id: more
                text: "⋯"
                Accessible.name: qsTr("More actions")
                onClicked: menu.popup(more, more.width - menu.width, more.height)
                Menu {
                    id: menu
                    MenuItem { text: qsTr("Keyboard shortcuts"); onTriggered: help.open() }
                    MenuItem {
                        text: qsTr("Stop tracking")
                        visible: ["on", "away"].includes(focusState.trackingState)
                        height: visible ? implicitHeight : 0
                        onTriggered: focusState.setTracking(false)
                    }
                    MenuItem { text: qsTr("Quit Focus"); onTriggered: Qt.quit() }
                }
            }
        }
    }

    Flickable {
        id: scroll
        anchors.fill: parent
        clip: true
        contentWidth: width
        contentHeight: body.implicitHeight
        flickableDirection: Flickable.VerticalFlick
        boundsBehavior: Flickable.StopAtBounds
        ScrollBar.vertical: ScrollBar { policy: ScrollBar.AsNeeded }

        ColumnLayout {
            id: body
            width: scroll.width
            spacing: 16

            Label {
                visible: text.length > 0
                text: focusState.error
                color: window.warningColor
                wrapMode: Text.Wrap
                Layout.fillWidth: true
                Layout.leftMargin: window.inset
                Layout.rightMargin: window.inset
                Accessible.role: Accessible.AlertMessage
            }

            GridLayout {
                columns: window.wide && !window.showingWeek ? 2 : 1
                columnSpacing: 32
                rowSpacing: 26
                Layout.fillWidth: true
                Layout.margins: window.inset
                Layout.topMargin: 13

                ColumnLayout {
                    visible: !window.showingWeek
                    Layout.fillWidth: true
                    Layout.alignment: Qt.AlignTop
                    Layout.preferredWidth: window.wide ? Math.min(410, window.width * 0.43) : -1
                    Layout.maximumWidth: window.wide ? 410 : 560
                    spacing: 28

                    Intention {
                        id: intention
                        Layout.fillWidth: true
                    }
                    Protection {
                        Layout.fillWidth: true
                        warningColor: window.warningColor
                        breachColor: window.breachColor
                    }
                }

                Activity {
                    Layout.fillWidth: true
                    Layout.alignment: Qt.AlignTop
                    Layout.maximumWidth: window.showingWeek ? 760 : 840
                    Layout.preferredWidth: window.wide ? window.width * 0.5 : -1
                    weekView: window.showingWeek
                    formatter: window.duration
                }
            }
        }
    }

    Dialog {
        id: help
        title: qsTr("Keyboard shortcuts")
        anchors.centerIn: parent
        width: Math.min(420, parent.width - 26)
        modal: true
        standardButtons: Dialog.Close
        Label {
            width: help.availableWidth
            wrapMode: Text.Wrap
            lineHeight: 1.45
            text: [qsTr("Today  ·  Ctrl+1"), qsTr("Week  ·  Ctrl+2"), qsTr("New intention  ·  Ctrl+N"),
                   qsTr("Hide window  ·  Ctrl+W"), qsTr("Quit Focus  ·  Ctrl+Q")].join("\n")
        }
    }
}
