import QtQuick
import Quickshell
import qs.Ui as ShellUi

ShellUi.BarIconButton {
    id: focusButton
    tooltipText: "Focus"
    Accessible.role: Accessible.Button
    Accessible.name: "Focus"

    iconComponent: Image {
        source: "icon.svg"
        width: 24
        height: 24
        fillMode: Image.PreserveAspectFit
    }

    Component.onCompleted: Quickshell.execDetached(["/usr/bin/focus", "--background"])
    onPressed: (mouseButton) => {
        if (mouseButton !== Qt.LeftButton) return
        const output = focusButton.QsWindow.window?.screen?.name || ""
        Quickshell.execDetached(["/usr/bin/focus", "--toggle",
            "--edge", focusButton.bar ? focusButton.bar.position : "top",
            "--monitor", output])
    }
}
