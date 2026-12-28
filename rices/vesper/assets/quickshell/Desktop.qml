// The desktop itself: an empty surface over the wallpaper, under the windows, that answers the right
// click with Ubuntu's desktop menu (a terminal, the files, the background, the displays, Settings).
// It draws nothing and runs no timer; the menu exists only while open.
import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland
import QtQuick

PanelWindow {
    id: desk
    anchors { top: true; bottom: true; left: true; right: true }
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"
    WlrLayershell.namespace: "naka-desktop"
    WlrLayershell.layer: WlrLayer.Bottom

    readonly property string bin: Quickshell.env("HOME") + "/.local/bin/"
    function run(args) { Quickshell.execDetached(args) }

    MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.RightButton | Qt.LeftButton
        onClicked: (e) => {
            if (e.button === Qt.RightButton) menu.openAt(e.x, e.y)
            else menu.close()
        }
    }

    PopupWindow {
        id: menu
        function openAt(x, y) { anchor.rect.x = x; anchor.rect.y = y; visible = true }
        function close() { visible = false }
        anchor.window: desk
        anchor.rect.width: 1
        anchor.rect.height: 1
        anchor.edges: Edges.Top | Edges.Left
        anchor.gravity: Edges.Bottom | Edges.Right
        implicitWidth: 240
        implicitHeight: body.implicitHeight + 12
        color: "transparent"

        HyprlandFocusGrab { windows: [menu]; active: menu.backingWindowVisible; onCleared: menu.close() }   // as in DockMenu.qml

        readonly property var entries: [
            { label: Theme.t("Open a terminal", "Ouvrir un terminal"), icon: 0xf120, act: () => desk.run([desk.bin + "naka-run", "terminal"]) },
            { label: Theme.t("Files", "Fichiers"), icon: 0xf07b, act: () => desk.run([desk.bin + "naka-run", "files"]) },
            { sep: true },
            { label: Theme.t("Change background…", "Changer le fond d'écran…"), icon: 0xf03e, act: () => desk.run([desk.bin + "naka-settings", "appearance"]) },
            { label: Theme.t("Display settings", "Paramètres d'affichage"), icon: 0xf108, act: () => desk.run([desk.bin + "naka-settings", "displays"]) },
            { label: Theme.t("Settings", "Paramètres"), icon: 0xf013, act: () => desk.run([desk.bin + "naka-settings"]) },
            { sep: true },
            { label: Theme.t("Keyboard shortcuts", "Raccourcis clavier"), icon: 0xf11c, act: () => desk.run([desk.bin + "naka-menu", "keys"]) }
        ]

        Rectangle {
            anchors.fill: parent; radius: 19; color: Theme.bg
            border.width: 1; border.color: Qt.rgba(1.00, 0.70, 0.42, 0.45)
            focus: true
            Keys.onEscapePressed: menu.close()
            Column {
                id: body
                anchors { left: parent.left; right: parent.right; top: parent.top; margins: 6 }
                Repeater {
                    model: menu.entries
                    delegate: Item {
                        required property var modelData
                        width: body.width; height: modelData.sep ? 9 : 32
                        Rectangle { visible: !!modelData.sep; anchors.centerIn: parent; width: parent.width - 16; height: 1; color: Theme.line }
                        Rectangle {
                            visible: !modelData.sep; anchors.fill: parent; radius: 12
                            color: ma.containsMouse ? Theme.surface2 : "transparent"
                            Row {
                                anchors { left: parent.left; leftMargin: 10; right: parent.right; rightMargin: 10; verticalCenter: parent.verticalCenter }
                                spacing: 10
                                Text { text: Theme.ic(modelData.icon || 0x20); font.family: Theme.icons; font.pixelSize: 13; width: 16
                                       color: Theme.second; anchors.verticalCenter: parent.verticalCenter }
                                Text { text: modelData.label || ""; width: parent.width - 26; elide: Text.ElideRight
                                       font.family: Theme.font; font.pixelSize: 12; color: Theme.text
                                       anchors.verticalCenter: parent.verticalCenter }
                            }
                            MouseArea { id: ma; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                        enabled: !modelData.sep; onClicked: { menu.close(); modelData.act() } }
                        }
                    }
                }
            }
        }
    }
}
