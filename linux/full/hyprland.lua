-- =============================================================================================
--  LARP Full — protected base of the Hyprland config (installed as ~/.config/hypr/hyprland.lua)
--  Written by LARP: changes here are lost at the next update. The look belongs to the rice
--  (rice apply <id>); your own settings (keyboard…) go in ~/.config/wsl-desktop/full/settings.lua.
--
--  What stays here, whatever the rice: the screen that follows the LARP Full window, LARP's helpers
--  (window size, clipboard, bridge to Windows), the keyboard layout, and these shortcuts
--  (Super, or Alt when Windows keeps the Super key):
--    Super+Enter terminal · Super+D apps · Super+Escape LARP menu · Super+Q close · Super+H hide
--    Super+Shift+H hidden windows · Super+V free/tiled window · Super+T free/tiled windows (all)
--    Super+F11 full screen · Super+arrows focus · Super+1…9 workspace · Super+Shift+1…9 move to
--    workspace · Super+M leave · Super+left/right mouse drag / resize · window edges: resize
--    Print: screenshot of a zone · Super+C: clipboard history
--  Windows are free by default (they open floating and centered, like on Windows; title bars come
--  from the apps: GTK_CSD=1); "tiled" in ~/.config/wsl-desktop/full/windows tiles them instead.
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
hl.env("GTK_CSD", "1")                     -- GTK apps draw their title bar (move, minimize, maximize, close)
hl.env("QT_QPA_PLATFORMTHEME", "qt6ct")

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
    hl.exec_cmd("systemctl --user start hyprpolkitagent.service")   -- password prompts of apps
    hl.exec_cmd("wl-paste --type text --watch cliphist store")  -- clipboard history (Super+C)
end)

-- Free windows: floating, centered on the screen, never bigger than it ------------------------
local function read(path)
    local f = io.open(path, "r"); if not f then return nil end
    local v = f:read("l"); f:close(); return v
end
local free = read(larp .. "windows") ~= "tiled"
hl.window_rule({ name = "larp-free-windows", match = { class = ".*" }, float = true, enabled = free })

local function xy(v)   -- {x=…, y=…} or {…, …}
    if type(v) ~= "table" then return nil end
    return v.x or v[1], v.y or v[2]
end
local function place(w)
    if not (w and w.floating and w.address) then return end
    local m = w.monitor or hl.get_active_monitor()
    local ww, wh = xy(w.size)
    if not (m and ww and wh) then return end
    local s = (m.scale and m.scale > 0) and m.scale or 1
    local mx, my, mw, mh = m.x or 0, m.y or 0, m.width / s, m.height / s
    local top = 52                                     -- room for a bar at the top
    local maxw, maxh = math.floor(mw * 0.9), math.floor((mh - top) * 0.9)
    local target = "address:" .. w.address
    if ww > maxw or wh > maxh then
        ww, wh = math.min(ww, maxw), math.min(wh, maxh)
        hl.dispatch(hl.dsp.window.resize({ x = ww, y = wh, window = target }))
    end
    hl.dispatch(hl.dsp.window.move({ x = math.floor(mx + (mw - ww) / 2),
                                     y = math.floor(my + top + (mh - top - wh) / 2), window = target }))
end
hl.on("window.open", function (w)
    if free then pcall(place, w) end
end)

-- Hide a window (its minimize button, Super+H) and bring it back (bar, LARP menu, Super+Shift+H)
local function hide(w)
    local target = w and w.address and ("address:" .. w.address) or nil
    hl.dispatch(hl.dsp.window.tag({ tag = "+hidden", window = target }))
    hl.dispatch(hl.dsp.window.move({ workspace = "special:hidden", follow = false, window = target }))
end
hl.on("window.minimize", function (w, minimized)
    if minimized == false then return end
    pcall(hide, w)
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
hl.bind(mod .. " + H", function () pcall(hide, hl.get_active_window()) end)
hl.bind(mod .. " + SHIFT + H", hl.dsp.exec_cmd(home .. "/.local/bin/larp-windows restore"))
hl.bind(mod .. " + T", hl.dsp.exec_cmd(home .. "/.local/bin/larp-windows mode toggle"))
hl.bind(mod .. " + C", hl.dsp.exec_cmd(home .. "/.local/bin/larp-menu clipboard"))
hl.bind("Print", hl.dsp.exec_cmd("hyprshot -m region -o " .. home .. "/Pictures"))
hl.bind("SHIFT + Print", hl.dsp.exec_cmd("hyprshot -m output -o " .. home .. "/Pictures"))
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
