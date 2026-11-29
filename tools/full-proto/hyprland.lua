-- LARP Full prototype — Hyprland 0.57+ test config (Lua), Jade & Tide look. Heavy on purpose:
-- blur, shadows, rounded corners and animations, to see whether the VM keeps up.
-- VMware notes (decision 0009): do not run vmware-user here (X11 resizing stalled Hyprland 0.53).
-- Window size: VMware "Autofit guest" ON + larp-autofit (started below) applies each new size.
-- Rendering only on change is the default (vmwgfx reports vblanks after ~1 ms).

hl.monitor({ output = "", mode = "preferred", position = "auto", scale = 1 })

local terminal = "kitty"
local menu = "wofi --show drun"

hl.on("hyprland.start", function ()
    hl.exec_cmd("swaybg -i " .. os.getenv("HOME") .. "/Pictures/larp.jpg -m fill")
    hl.exec_cmd("waybar")
    -- follow the VMware window size (see tools/full-proto/autofit.sh)
    hl.exec_cmd(os.getenv("HOME") .. "/.local/bin/larp-autofit")
    -- clipboard shared with Windows (see tools/full-proto/clipboard.sh)
    hl.exec_cmd(os.getenv("HOME") .. "/.local/bin/larp-clipboard")
    -- fast channel to the LARP Full window (see tools/full-proto/bridge.py)
    hl.exec_cmd(os.getenv("HOME") .. "/.local/bin/larp-bridge")
end)

hl.env("XCURSOR_SIZE", "24")
hl.env("HYPRCURSOR_SIZE", "24")

hl.config({
    general = {
        gaps_in = 6,
        gaps_out = 14,
        border_size = 2,
        col = {
            active_border = { colors = {"rgba(d7b46aee)", "rgba(5dbba6ee)"}, angle = 45 },
            inactive_border = "rgba(1a2350aa)",
        },
        layout = "dwindle",
    },
    decoration = {
        rounding = 14,
        rounding_power = 2,
        active_opacity = 0.96,
        inactive_opacity = 0.88,
        shadow = { enabled = true, range = 24, render_power = 3, color = 0xcc05081a },
        blur = { enabled = true, size = 8, passes = 3, vibrancy = 0.2 },
    },
    animations = { enabled = true },
    cursor = { no_hardware_cursors = true },
    input = { kb_layout = "fr", follow_mouse = 1 },
    debug = { disable_logs = false },
    misc = { force_default_wallpaper = 0, disable_hyprland_logo = true },
    dwindle = { preserve_split = true },
})

hl.curve("tide", { type = "bezier", points = { {0.22, 1}, {0.36, 1} } })
hl.curve("easy", { type = "spring", mass = 1, stiffness = 238.1191, damping = 24.21279333 })
hl.animation({ leaf = "windowsIn",  enabled = true, speed = 4.1, spring = "easy", style = "popin 80%" })
hl.animation({ leaf = "windowsOut", enabled = true, speed = 2,   bezier = "tide", style = "popin 80%" })
hl.animation({ leaf = "border",     enabled = true, speed = 6,   bezier = "tide" })
hl.animation({ leaf = "fade",       enabled = true, speed = 4,   bezier = "tide" })
hl.animation({ leaf = "workspaces", enabled = true, speed = 4,   bezier = "tide", style = "slide" })

local mod = "SUPER"
for _, m in ipairs({ mod, "ALT" }) do   -- Alt too: Windows may keep the Super key
    hl.bind(m .. " + RETURN", hl.dsp.exec_cmd(terminal))
    hl.bind(m .. " + D", hl.dsp.exec_cmd(menu))
    -- Full screen of the LARP Full window on Windows (also F11 when the window has the focus)
    hl.bind(m .. " + F11", hl.dsp.exec_cmd(os.getenv("HOME") .. "/.local/bin/larp-bridge notify fullscreen"))
end
hl.bind(mod .. " + Q", hl.dsp.window.close())
hl.bind(mod .. " + M", hl.dsp.exec_cmd("hyprctl dispatch 'hl.dsp.exit()'"))
hl.bind(mod .. " + V", hl.dsp.window.float({ action = "toggle" }))
hl.bind(mod .. " + left",  hl.dsp.focus({ direction = "left" }))
hl.bind(mod .. " + right", hl.dsp.focus({ direction = "right" }))
hl.bind(mod .. " + up",    hl.dsp.focus({ direction = "up" }))
hl.bind(mod .. " + down",  hl.dsp.focus({ direction = "down" }))
for i = 1, 5 do   -- key codes, so the number row works on AZERTY too (code:10 = the "1" key)
    hl.bind(mod .. " + code:" .. (9 + i),         hl.dsp.focus({ workspace = i }))
    hl.bind(mod .. " + SHIFT + code:" .. (9 + i), hl.dsp.window.move({ workspace = i }))
end
hl.bind(mod .. " + mouse:272", hl.dsp.window.drag(),   { mouse = true })
hl.bind(mod .. " + mouse:273", hl.dsp.window.resize(), { mouse = true })
