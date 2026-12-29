// Vesper colors and fonts for the widgets
pragma Singleton
import QtQuick
import Quickshell

Singleton {
    id: theme
    // Nakaniwa's words follow the language of Settings › Region & Language (LANG): French or English
    readonly property bool fr: Qt.locale().name.startsWith("fr")
    function t(en, fr) { return theme.fr ? fr : en }
    readonly property color bg: "#f61c1226"
    readonly property color glass: "#a61c1226"     // the rail: blurred behind (assets/hypr/rice.lua)
    readonly property color surface: "#2d1e3b"
    readonly property color surface2: "#3a274a"
    readonly property color line: "#5d4669"
    readonly property color text: "#f1e5e8"
    readonly property color bright: "#fff7f1"
    readonly property color dim: "#b7a3bc"
    readonly property color mute: "#8a7494"
    readonly property color accent: "#ffb26b"
    readonly property color accentSoft: "#ffd9a8"
    readonly property color second: "#f08aa0"
    readonly property color secondSoft: "#f7b5c1"
    readonly property color third: "#c0a8ff"
    readonly property color red: "#ff6474"
    readonly property color textOnAccent: "#1c1226"
    readonly property string font: "Inter"
    readonly property string display: "Inter Display"
    readonly property string icons: "Symbols Nerd Font"
    // a Nerd Font icon from its code point (0xf011, 0xf0493…)
    function ic(cp) { return String.fromCodePoint(cp) }
}
