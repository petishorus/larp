// The apps pinned to the dock, kept in ~/.config/wsl-desktop/full/dock-pins (one desktop entry id
// per line, in order). The file is the user's, not the rice's: re-applying a rice keeps it.
pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
    id: pins
    readonly property var defaults: ["firefox", "thunar", "com.mitchellh.ghostty", "org.gnome.TextEditor"]
    property var ids: defaults

    function has(id) { return ids.indexOf(id) >= 0 }
    function toggle(id) {
        const next = has(id) ? ids.filter(x => x !== id) : ids.concat([id])
        ids = next
        file.setText(next.join("\n") + "\n")
    }

    FileView {
        id: file
        path: Quickshell.env("HOME") + "/.config/wsl-desktop/full/dock-pins"
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onLoaded: pins.ids = text().split("\n").map(s => s.trim()).filter(s => s.length > 0 && !s.startsWith("#"))
        onLoadFailed: pins.ids = pins.defaults
    }
}
