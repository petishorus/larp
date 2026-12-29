// The time, large and thin, in the sky of the wallpaper (under the windows, takes no click).
import Quickshell
import Quickshell.Wayland
import QtQuick

PanelWindow {
    id: sky
    anchors { top: true; right: true }
    margins { top: 40; right: 64 }
    exclusionMode: ExclusionMode.Ignore
    implicitWidth: col.implicitWidth + 8
    implicitHeight: col.implicitHeight + 8
    color: "transparent"
    mask: Region {}
    WlrLayershell.namespace: "naka-skyclock"
    WlrLayershell.layer: WlrLayer.Bottom

    SystemClock { id: clock; precision: SystemClock.Minutes }

    Column {
        id: col
        anchors.right: parent.right
        spacing: -4
        Text { anchors.right: parent.right; text: Qt.formatTime(clock.date, "HH:mm")
               font.family: Theme.display; font.pixelSize: 124; font.weight: Font.ExtraLight; renderType: Text.CurveRendering; font.letterSpacing: -4; color: Theme.bright }
        Text { anchors.right: parent.right; rightPadding: 6; text: clock.date.toLocaleDateString(Qt.locale(), "dddd d MMMM")
               font.family: Theme.font; font.pixelSize: 19; font.weight: Font.Light; color: Theme.accentSoft }
    }
}
