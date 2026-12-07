import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

ApplicationWindow {
    id: window
    title: qsTr("Focus")
    width: 800
    height: 660
    minimumWidth: 250
    minimumHeight: 250
    flags: Qt.Window | Qt.FramelessWindowHint
    color: palette.window
    readonly property bool wide: width >= 700
    property bool showingWeek: false
    property bool revealPauses: false
    readonly property int inset: width >= 400 ? 16 : 10
    readonly property color warningColor: "#f59e0b"
    readonly property color breachColor: "#f87171"

    // Match the desktop OLED tokens in ui/styles.css, independent of the compositor theme.
    palette.window: "#000000"
    palette.windowText: "#fafafa"
    palette.text: "#fafafa"
    palette.base: "#060607"
    palette.alternateBase: "#18181b"
    palette.button: "#222225"
    palette.buttonText: "#a1a1aa"
    palette.mid: "#1c1c1e"
    palette.midlight: "#171719"
    palette.placeholderText: "#a1a1aa"
    palette.highlight: "#71717a"
    palette.highlightedText: "#fafafa"
    font.family: geist.status === FontLoader.Ready ? geist.name : "sans-serif"
    font.pixelSize: 13

    FontLoader { id: geist; source: "qrc:/Geist.woff2" }

    function duration(seconds) {
        if (seconds > 0 && seconds < 60)
            return qsTr("<1m")
        const mins = Math.floor(seconds / 60)
        const hours = Math.floor(mins / 60)
        return hours ? qsTr("%1h %2m").arg(hours).arg(mins % 60) : qsTr("%1m").arg(mins)
    }

    function showToday() {
        revealPauses = false
        showingWeek = false
        scroll.contentY = 0
    }

    function editIntention() {
        showToday()
        if (!focusState.intention.title)
            intention.startEditing()
    }

    function showPauses() {
        showToday()
        revealPauses = true
        Qt.callLater(scrollToPauses)
    }

    function scrollToPauses() {
        if (!revealPauses || showingWeek)
            return
        const y = protection.mapToItem(scroll.contentItem, 0, 0).y
        // Switching from Week resizes the scroll content after the cards become visible.
        if (y + protection.height > scroll.contentHeight)
            return
        revealPauses = false
        scroll.contentY = Math.max(0, Math.min(y - inset, scroll.contentHeight - scroll.height))
    }

    onShowingWeekChanged: {
        if (showingWeek)
            revealPauses = false
        scroll.contentY = 0
    }
    Shortcut { sequence: "Ctrl+1"; onActivated: window.showToday() }
    Shortcut { sequence: "Ctrl+2"; onActivated: window.showingWeek = true }
    Shortcut { sequence: "Ctrl+N"; onActivated: window.editIntention() }
    Shortcut { sequence: "Ctrl+W"; onActivated: window.close() }
    Shortcut { sequences: [StandardKey.Quit]; onActivated: Qt.quit() }
    Shortcut { sequence: "?"; onActivated: help.open() }

    Flickable {
        id: scroll
        anchors.fill: parent
        clip: true
        contentWidth: width
        contentHeight: body.implicitHeight + 12
        onContentHeightChanged: {
            if (window.revealPauses)
                Qt.callLater(window.scrollToPauses)
        }
        flickableDirection: Flickable.VerticalFlick
        boundsBehavior: Flickable.StopAtBounds
        ScrollBar.vertical: ScrollBar { policy: ScrollBar.AsNeeded }

        ColumnLayout {
            id: body
            width: Math.min(scroll.width - 2 * window.inset, 920)
            x: (scroll.width - width) / 2
            spacing: 6

            Pane {
                Layout.alignment: Qt.AlignHCenter
                Layout.topMargin: 8
                padding: 4
                background: Rectangle {
                    color: palette.base
                    border.color: palette.mid
                    radius: height / 2
                }
                RowLayout {
                    spacing: 4
                    ActionButton {
                        text: window.duration(focusState.activeSeconds)
                        Accessible.name: qsTr("%1 on screens today").arg(text)
                        selected: true
                        onClicked: window.showToday()
                    }
                    Rectangle {
                        width: 1
                        height: 16
                        color: palette.mid
                    }
                    ActionButton {
                        id: dockIntention
                        readonly property string remaining: focusState.intention.title
                            ? window.duration(focusState.intentionSeconds) : ""
                        Layout.preferredWidth: Math.min(260, implicitWidth, body.width - 126)
                        text: focusState.intention.title || qsTr("Set intention")
                        Accessible.name: remaining ? qsTr("%1, %2 left").arg(text).arg(remaining) : text
                        selected: true
                        onClicked: window.editIntention()
                        contentItem: RowLayout {
                            spacing: 7
                            Label {
                                text: dockIntention.text
                                textFormat: Text.PlainText
                                font.pixelSize: 12
                                elide: Text.ElideRight
                                Layout.fillWidth: true
                            }
                            Label {
                                visible: dockIntention.remaining.length > 0
                                text: dockIntention.remaining
                                font.pixelSize: 11
                                color: palette.buttonText
                            }
                        }
                    }
                    Rectangle {
                        width: 1
                        height: 16
                        color: palette.mid
                    }
                    ActionButton {
                        objectName: "dockDns"
                        text: qsTr("DNS")
                        Accessible.name: qsTr("DNS protection")
                        quiet: true
                        onClicked: window.showPauses()
                    }
                }
            }

            Pane {
                id: panel
                Layout.fillWidth: true
                padding: window.inset
                topPadding: 12
                background: Rectangle {
                    color: palette.window
                    border.color: palette.mid
                    radius: 16
                }

                ColumnLayout {
                    anchors.fill: parent
                    spacing: 12

                    RowLayout {
                        Layout.fillWidth: true
                        Rectangle {
                            Layout.preferredWidth: range.width + 6
                            Layout.preferredHeight: range.height + 6
                            color: palette.base
                            border.color: palette.mid
                            radius: height / 2

                            RowLayout {
                                id: range
                                anchors.centerIn: parent
                                spacing: 0
                                ActionButton {
                                    objectName: "todayTab"
                                    text: qsTr("Today")
                                    quiet: true
                                    selected: !window.showingWeek
                                    Accessible.description: selected ? qsTr("Selected") : ""
                                    onClicked: window.showToday()
                                }
                                ActionButton {
                                    objectName: "weekTab"
                                    text: qsTr("Week")
                                    quiet: true
                                    selected: window.showingWeek
                                    Accessible.description: selected ? qsTr("Selected") : ""
                                    onClicked: window.showingWeek = true
                                }
                            }
                        }

                        Item { Layout.fillWidth: true }
                        ActionButton {
                            id: more
                            text: "⋯"
                            quiet: true
                            Accessible.name: qsTr("More actions")
                            onClicked: menu.popup(more, more.width - menu.width, more.height)
                            Menu {
                                id: menu
                                padding: 4
                                background: Rectangle {
                                    radius: 8
                                    color: "#0d0d10"
                                    border.color: palette.mid
                                }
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

                    Label {
                        visible: text.length > 0
                        text: focusState.error
                        color: window.warningColor
                        wrapMode: Text.Wrap
                        Layout.fillWidth: true
                        Accessible.role: Accessible.AlertMessage
                    }

                    ScreenSummary {
                        visible: !window.showingWeek
                        Layout.fillWidth: true
                        formatter: window.duration
                    }

                    Intention {
                        id: intention
                        visible: !window.showingWeek
                        Layout.fillWidth: true
                        formatter: window.duration
                    }

                    GridLayout {
                        visible: !window.showingWeek
                        columns: window.wide ? 2 : 1
                        columnSpacing: 12
                        rowSpacing: 12
                        Layout.fillWidth: true

                        Activity {
                            Layout.fillWidth: true
                            Layout.fillHeight: window.wide
                            Layout.alignment: Qt.AlignTop
                            Layout.preferredWidth: window.wide ? panel.availableWidth * 0.52 : -1
                            formatter: window.duration
                        }
                        Protection {
                            id: protection
                            Layout.fillWidth: true
                            Layout.fillHeight: window.wide
                            Layout.alignment: Qt.AlignTop
                            Layout.preferredWidth: window.wide ? panel.availableWidth * 0.48 : -1
                            breachColor: window.breachColor
                        }
                    }

                    Week {
                        visible: window.showingWeek
                        Layout.fillWidth: true
                        formatter: window.duration
                    }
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
        background: Rectangle {
            radius: 13
            color: "#0d0d10"
            border.color: palette.mid
        }
        Label {
            width: help.availableWidth
            wrapMode: Text.Wrap
            lineHeight: 1.45
            text: [qsTr("Today  ·  Ctrl+1"), qsTr("Week  ·  Ctrl+2"), qsTr("New intention  ·  Ctrl+N"),
                   qsTr("Hide window  ·  Ctrl+W"), qsTr("Quit Focus  ·  Ctrl+Q")].join("\n")
        }
    }
}
