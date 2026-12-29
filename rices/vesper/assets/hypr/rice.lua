-- Vesper: what [hyprland] in rice.toml does not cover.
-- Loaded after Nakaniwa's protected base: no hl.monitor, no kb_layout, no base shortcut here.
hl.config({
    decoration = { rounding_power = 2.4, blur = { vibrancy = 0.35, vibrancy_darkness = 0.2 }, shadow = { range = 46, render_power = 3, offset = { 0, 12 } } },
    dwindle = { preserve_split = true },
    plugin = { hyprbars = { bar_height = 32, bar_padding = 14, bar_color = "rgba(1c1226d8)", inactive_button_color = "rgba(5d4669ff)" } },
})

-- the glass of the rail and of the panels
hl.layer_rule({ name = "vesper-glass", match = { namespace = "^naka-(dock|control|datemenu)$" }, blur = true, ignore_alpha = 0.3 })

-- slow, long movements, like the light at that hour
hl.curve("dusk", { type = "bezier", points = { {0.22, 1}, {0.24, 1} } })
hl.curve("lift", { type = "spring", mass = 1, stiffness = 150, damping = 20 })
hl.animation({ leaf = "windowsIn",  enabled = true, speed = 5, spring = "lift", style = "slide bottom" })
hl.animation({ leaf = "windowsOut", enabled = true, speed = 3, bezier = "dusk", style = "popin 85%" })
hl.animation({ leaf = "border",     enabled = true, speed = 8, bezier = "dusk" })
hl.animation({ leaf = "fade",       enabled = true, speed = 5, bezier = "dusk" })
hl.animation({ leaf = "workspaces", enabled = true, speed = 6, bezier = "dusk", style = "slidefadevert 25%" })

-- The window switcher of the shell (Switcher.qml) takes Alt+Tab (hyprland.lua)
_G.naka_switcher = true
