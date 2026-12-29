// Porcelain colors and fonts for the widgets
pragma Singleton
import QtQuick
import Quickshell

Singleton {
    id: theme
    // Nakaniwa's words follow the language of Settings › Region & Language (LANG): French or English
    readonly property bool fr: Qt.locale().name.startsWith("fr")
    function t(en, fr) { return theme.fr ? fr : en }
    readonly property color bg: "#f5f6f4"
    readonly property color surface: "#e9edee"
    readonly property color surface2: "#dde4e8"
    readonly property color line: "#b9c5ce"
    readonly property color text: "#22303f"
    readonly property color bright: "#0f1c2b"
    readonly property color dim: "#5c6b7a"
    readonly property color mute: "#8492a0"
    readonly property color accent: "#2450a4"
    readonly property color accentSoft: "#3d6cc4"
    readonly property color second: "#2c8069"
    readonly property color secondSoft: "#23705b"
    readonly property color third: "#a9782a"
    readonly property color red: "#c2413f"
    readonly property color textOnAccent: "#ffffff"
    readonly property string font: "Inter"
    readonly property string icons: "Symbols Nerd Font"
    // a Nerd Font icon from its code point (0xf011, 0xf0493…)
    function ic(cp) { return String.fromCodePoint(cp) }
}
