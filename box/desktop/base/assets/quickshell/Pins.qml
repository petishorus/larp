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

    // start an app; one that runs in a terminal (Neovim…) in the user's terminal, as Quickshell's
    // execute() would start it with no window. discrete: true on the discrete GPU (prime-run),
    // false on the default one, left out: as the app asks (PrefersNonDefaultGPU, as GNOME does)
    function run(e, discrete) {
        if (!e) return
        const onDgpu = discrete === undefined ? prefersDgpu(e) : (discrete && dgpu)
        const cmd = e.runInTerminal ? [home + "/.local/bin/larp-run", "terminal", "-e"].concat(e.command) : e.command
        if (onDgpu) Quickshell.execDetached([home + "/.local/bin/prime-run"].concat(cmd))
        else if (e.runInTerminal) Quickshell.execDetached(cmd)
        else e.execute()
    }

    // a discrete GPU (prime-run --check), and the apps that ask for it in their desktop file
    readonly property string home: Quickshell.env("HOME")
    property bool dgpu: false
    property var dgpuApps: []
    function prefersDgpu(e) { return dgpu && !!e && dgpuApps.indexOf(e.id) >= 0 }
    Process {
        running: true
        command: ["sh", "-c", "$HOME/.local/bin/prime-run --check || exit 0; echo dgpu; " +
                  "grep -lsx 'PrefersNonDefaultGPU=true' /usr/share/applications/*.desktop " +
                  "/var/lib/flatpak/exports/share/applications/*.desktop $HOME/.local/share/applications/*.desktop"]
        stdout: StdioCollector {
            onStreamFinished: {
                const lines = this.text.split("\n").filter(s => s)
                pins.dgpu = lines[0] === "dgpu"
                pins.dgpuApps = lines.slice(1).map(p => p.slice(p.lastIndexOf("/") + 1).replace(/\.desktop$/, ""))
            }
        }
    }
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
