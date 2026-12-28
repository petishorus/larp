// Basalt colors and fonts for the widgets
pragma Singleton
import QtQuick
import Quickshell

Singleton {
    id: theme
    // Nakaniwa's words follow the language of Settings › Region & Language (LANG): French or English
    readonly property bool fr: Qt.locale().name.startsWith("fr")
    function t(en, fr) { return theme.fr ? fr : en }
    readonly property color bg: "#0e0f11"
    readonly property color surface: "#1a1c1f"
    readonly property color surface2: "#24262a"
    readonly property color line: "#383b41"
    readonly property color text: "#d6d8dc"
    readonly property color bright: "#f5f6f7"
    readonly property color dim: "#8d9199"
    readonly property color mute: "#63676f"
    readonly property color accent: "#ff6b3d"
    readonly property color accentSoft: "#ffa583"
    readonly property color second: "#b4b9c2"
    readonly property color secondSoft: "#d6d8dc"
    readonly property color third: "#8b9099"
    readonly property color red: "#f2555a"
    readonly property color textOnAccent: "#0e0f11"
    readonly property string narrow: "IBM Plex Sans"     // small labels (tiles, meters)
    readonly property string font: "IBM Plex Mono"
    readonly property string icons: "Symbols Nerd Font"
    // a Nerd Font icon from its code point (0xf011, 0xf0493…)
    function ic(cp) { return String.fromCodePoint(cp) }
}
