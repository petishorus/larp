-- Porcelain: what [hyprland] in rice.toml does not cover.
-- Loaded after Nakaniwa's protected base: no hl.monitor, no kb_layout, no base shortcut here.
hl.config({
    decoration = { rounding_power = 2.4, blur = { vibrancy = 0.1, brightness = 1.05 }, shadow = { range = 40, render_power = 3, offset = { 0, 10 } } },
    dwindle = { preserve_split = true },
    plugin = { hyprbars = { bar_height = 30, bar_padding = 12, inactive_button_color = "rgba(b9c5ceff)" } },
})

-- calm movements: things settle, nothing bounces
hl.curve("settle", { type = "bezier", points = { {0.16, 1}, {0.3, 1} } })
hl.animation({ leaf = "windowsIn",  enabled = true, speed = 5, bezier = "settle", style = "popin 92%" })
hl.animation({ leaf = "windowsOut", enabled = true, speed = 3, bezier = "settle", style = "popin 94%" })
hl.animation({ leaf = "border",     enabled = true, speed = 6, bezier = "settle" })
hl.animation({ leaf = "fade",       enabled = true, speed = 4, bezier = "settle" })
hl.animation({ leaf = "workspaces", enabled = true, speed = 5, bezier = "settle", style = "slidefade 20%" })

-- The window switcher of the shell (Switcher.qml) takes Alt+Tab (hyprland.lua)
_G.naka_switcher = true
