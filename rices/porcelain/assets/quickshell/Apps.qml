// The apps of the dock: the pinned ones, then the other open ones, each with its windows.
// Nothing polls: the list follows Wayland's toplevel events.
pragma Singleton
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import QtQuick

Singleton {
    id: apps
    readonly property var ignored: ["naka-calendar", "Nakaniwa Calendar"]

    // the windows hidden by Nakaniwa (minimize button, Super+H, a click on the active app)
    readonly property var hidden: Hyprland.toplevels.values
        .filter(t => t.workspace && t.workspace.name === "special:hidden" && t.wayland).map(t => t.wayland)

    // one entry per app: { id, entry, windows: [Toplevel], pinned }
    property var list: []
    function rebuild() {
        const out = [], byId = {}
        for (const id of Pins.ids) {
            const a = { id: id, entry: DesktopEntries.byId(id), windows: [], pinned: true }
            out.push(a); byId[id] = a
        }
        for (const t of ToplevelManager.toplevels.values) {
            if (!t.appId || ignored.indexOf(t.appId) >= 0) continue
            const e = DesktopEntries.heuristicLookup(t.appId), id = e ? e.id : t.appId
            let a = byId[id]
            if (!a) { a = { id: id, entry: e, windows: [], pinned: false }; out.push(a); byId[id] = a }
            a.windows.push(t)
        }
        list = out
    }
    Connections { target: ToplevelManager.toplevels; function onValuesChanged() { apps.rebuild() } }
    Connections { target: Pins; function onIdsChanged() { apps.rebuild() } }
    Connections { target: DesktopEntries; function onApplicationsChanged() { apps.rebuild() } }
    Component.onCompleted: rebuild()

    function name(a) { return a.entry ? a.entry.name : a.id }
    function icon(a) { return Quickshell.iconPath(a && a.entry && a.entry.icon ? a.entry.icon : (a ? a.id : ""), "application-x-executable") }
    function launch(a) {
        if (a.entry) Pins.run(a.entry)
        else Quickshell.execDetached(["sh", "-c", a.id])
    }
    // no window: start it; its active window: hide it (like Windows); else its next window
    function click(a) {
        const w = a.windows
        if (w.length === 0) { launch(a); return }
        const i = w.findIndex(t => t.activated)
        if (i >= 0 && w.length === 1) { w[i].minimized = true; return }
        w[(i + 1) % w.length].activate()
    }
}
