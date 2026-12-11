// Jade & Tide colors and fonts for the Settings app (same values as the base rice's Theme.qml)
pragma Singleton
import QtQuick
import Quickshell

Singleton {
    id: theme
    // The words follow the language of Region & Language (LANG): French or English
    readonly property bool fr: Qt.locale().name.startsWith("fr")
    function t(en, fr) { return theme.fr ? fr : en }
    readonly property color bg: "#f00b1230"
    readonly property color surface: "#141c45"
    readonly property color surface2: "#1a2350"
    readonly property color line: "#3a4677"
    readonly property color text: "#d9dee9"
    readonly property color bright: "#eef3f8"
    readonly property color dim: "#8f9abd"
    readonly property color mute: "#5b6890"
    readonly property color gold: "#d7b46a"
    readonly property color sand: "#f2dca0"
    readonly property color jade: "#5dbba6"
    readonly property color mint: "#a6dcbc"
    readonly property color sky: "#8cc4ff"
    readonly property color red: "#e8788a"
    readonly property color navy: "#0b1230"
    readonly property string font: "Inter"
    readonly property string icons: "Symbols Nerd Font"
    // a Nerd Font icon from its code point (0xf011, 0xf0493…)
    function ic(cp) { return String.fromCodePoint(cp) }
}
