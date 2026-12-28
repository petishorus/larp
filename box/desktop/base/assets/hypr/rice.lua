-- Jade & Tide (the default look of Nakaniwa): what [hyprland] in rice.toml does not cover.
-- Loaded after Nakaniwa's protected base: no hl.monitor, no kb_layout, no base shortcut here.
hl.config({
    decoration = { rounding_power = 2, blur = { vibrancy = 0.2 }, shadow = { range = 24, render_power = 3 } },
    dwindle = { preserve_split = true },
})

hl.curve("tide", { type = "bezier", points = { {0.22, 1}, {0.36, 1} } })
hl.curve("easy", { type = "spring", mass = 1, stiffness = 238.1191, damping = 24.21279333 })
hl.animation({ leaf = "windowsIn",  enabled = true, speed = 4.1, spring = "easy", style = "popin 80%" })
hl.animation({ leaf = "windowsOut", enabled = true, speed = 2,   bezier = "tide", style = "popin 80%" })
hl.animation({ leaf = "border",     enabled = true, speed = 6,   bezier = "tide" })
hl.animation({ leaf = "fade",       enabled = true, speed = 4,   bezier = "tide" })
hl.animation({ leaf = "workspaces", enabled = true, speed = 4,   bezier = "tide", style = "slide" })

-- The window switcher of the shell (Switcher.qml) takes Alt+Tab (hyprland.lua)
_G.naka_switcher = true
