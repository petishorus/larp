-- Basalt: what [hyprland] in rice.toml does not cover.
-- Loaded after Nakaniwa's protected base: no hl.monitor, no kb_layout, no base shortcut here.
hl.config({
    dwindle = { preserve_split = true },
    plugin = { hyprbars = { bar_height = 26, bar_text_font = "IBM Plex Mono", bar_text_align = "left", bar_padding = 10, bar_blur = false, inactive_button_color = "rgba(383b41ff)" } },
})

-- short, straight movements
hl.curve("cut", { type = "bezier", points = { {0.2, 0.9}, {0.1, 1} } })
hl.animation({ leaf = "windowsIn",  enabled = true, speed = 1.8, bezier = "cut", style = "popin 96%" })
hl.animation({ leaf = "windowsOut", enabled = true, speed = 1.2, bezier = "cut", style = "popin 98%" })
hl.animation({ leaf = "border",     enabled = true, speed = 2,   bezier = "cut" })
hl.animation({ leaf = "fade",       enabled = true, speed = 1.6, bezier = "cut" })
hl.animation({ leaf = "workspaces", enabled = true, speed = 2,   bezier = "cut", style = "slidevert" })

-- The window switcher of the shell (Switcher.qml) takes Alt+Tab (hyprland.lua)
_G.naka_switcher = true
