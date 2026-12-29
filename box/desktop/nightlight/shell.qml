// Nakaniwa night light: a warm, click-through veil over the whole screen (record 0018). On WSL the
// Nakaniwa window shows what Hyprland captures: hyprsunset (the monitor's colors) and Hyprland's
// screen shader are not in that capture, a layer surface is. Started by naka-settings and by
// naka-session while the night light is on; NAKA_NIGHT_LEVEL 1–3 sets how warm.
import Quickshell
import Quickshell.Wayland
import QtQuick

ShellRoot {
    readonly property real strength: ({ "1": 0.09, "2": 0.14, "3": 0.20 })[Quickshell.env("NAKA_NIGHT_LEVEL") || "2"] || 0.14
    Variants {
        model: Quickshell.screens
        PanelWindow {
            required property var modelData
            screen: modelData
            anchors { top: true; bottom: true; left: true; right: true }
            exclusionMode: ExclusionMode.Ignore
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.namespace: "naka-nightlight"
            WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
            mask: Region {}                       // every click goes through
            color: Qt.rgba(1.0, 0.45, 0.05, strength)
        }
    }
}
