-- =============================================================================================
--  LARP Full — protected base of the Hyprland config (installed as ~/.config/hypr/hyprland.lua)
--  Written by LARP: changes here are lost at the next update. The look belongs to the rice
--  (rice apply <id>); your own settings (keyboard…) go in ~/.config/wsl-desktop/full/settings.lua.
--
--  What stays here, whatever the rice: the screen that follows the LARP Full window, LARP's helpers
--  (window size, clipboard, bridge to Windows), the keyboard layout, and these shortcuts
--  (Super, or Alt when Windows keeps the Super key):
--    Super+Enter terminal · Super+D apps · Super+Escape LARP menu · Super+Q close · Super+V float
--    Super+F11 full screen · Super+arrows focus · Super+1…9 workspace · Super+Shift+1…9 move to
--    workspace · Super+M leave · Super+left/right mouse drag / resize · window edges: resize
--  A rice adds its own shortcuts (other keys) in assets/hypr/rice.lua. See decision 0013.
-- =============================================================================================
local home = os.getenv("HOME")
local larp = home .. "/.config/wsl-desktop/full/"

-- The screen follows the LARP Full window (larp-autofit, larp-bridge): the last size they set is
-- loaded again on every reload, so applying a rice does not change the resolution or the scale.
hl.monitor({ output = "", mode = "preferred", position = "auto", scale = 1 })
do
    local m = home .. "/.cache/wsl-desktop/full/monitor.lua"
    local f = io.open(m, "r")
    if f then f:close(); pcall(require, m) end
end

hl.env("XCURSOR_SIZE", "24")
hl.env("HYPRCURSOR_SIZE", "24")

hl.config({
    cursor = { no_hardware_cursors = true },                -- VMware: no hardware cursor plane
    input = { kb_layout = "us", follow_mouse = 1 },          -- the layout comes from settings.lua
    misc = { force_default_wallpaper = 0, disable_hyprland_logo = true },
    -- like on Windows: drag the edge of a window (or the gap between two) to resize it
    general = { resize_on_border = true, extend_border_grab_area = 15, hover_icon_on_border = true },
    debug = { disable_logs = false },
})

hl.on("hyprland.start", function ()
    hl.exec_cmd(home .. "/.local/bin/larp-autofit")      -- the screen follows the LARP Full window
    hl.exec_cmd(home .. "/.local/bin/larp-clipboard")    -- clipboard shared with Windows
    hl.exec_cmd(home .. "/.local/bin/larp-bridge")       -- fast channel to the LARP Full window
    hl.exec_cmd(home .. "/.local/bin/larp-session start")   -- the rice's wallpaper, bar, widgets…
end)

local run = home .. "/.local/bin/larp-run "
for _, m in ipairs({ "SUPER", "ALT" }) do
    hl.bind(m .. " + RETURN", hl.dsp.exec_cmd(run .. "terminal"))
    hl.bind(m .. " + D", hl.dsp.exec_cmd(run .. "launcher"))
    hl.bind(m .. " + F11", hl.dsp.exec_cmd(home .. "/.local/bin/larp-bridge notify fullscreen"))
    hl.bind(m .. " + Escape", hl.dsp.exec_cmd(home .. "/.local/bin/larp-menu"))
end
local mod = "SUPER"
hl.bind(mod .. " + Q", hl.dsp.window.close())
hl.bind(mod .. " + M", hl.dsp.exec_cmd("hyprctl dispatch 'hl.dsp.exit()'"))
hl.bind(mod .. " + V", hl.dsp.window.float({ action = "toggle" }))
hl.bind(mod .. " + left",  hl.dsp.focus({ direction = "left" }))
hl.bind(mod .. " + right", hl.dsp.focus({ direction = "right" }))
hl.bind(mod .. " + up",    hl.dsp.focus({ direction = "up" }))
hl.bind(mod .. " + down",  hl.dsp.focus({ direction = "down" }))
for i = 1, 9 do   -- key codes: the number row works on every layout (code:10 = the "1" key)
    hl.bind(mod .. " + code:" .. (9 + i),         hl.dsp.focus({ workspace = i }))
    hl.bind(mod .. " + SHIFT + code:" .. (9 + i), hl.dsp.window.move({ workspace = i }))
end
hl.bind(mod .. " + mouse:272", hl.dsp.window.drag(),   { mouse = true })
hl.bind(mod .. " + mouse:273", hl.dsp.window.resize(), { mouse = true })

-- Your settings (keyboard layout…), then the rice. Errors there do not break the base.
for _, f in ipairs({ larp .. "settings.lua", larp .. "rice.lua" }) do
    local file = io.open(f, "r")
    if file then
        file:close()
        local ok, err = pcall(require, f)
        if not ok then print("LARP: " .. f .. ": " .. tostring(err)) end
    end
end
