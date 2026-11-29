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
--    Super+Left/Right half of the screen · Super+Up maximize · Super+Down back / hide
--    Super+G arrange the windows · Super+Tab next window · Super+F11 full screen
--    Super+1…9 workspace · Super+Shift+1…9 move to workspace · Super+M leave
--    Super+left/right mouse drag / resize · window edges: resize · Print: screenshot of a zone
--    Super+C: clipboard history
--  Windows are free by default, like on Windows: they open floating and centered, with a title bar
--  (the hyprbars plugin, built by larp-plugins: hide, maximize, close; drag it; double-click to
--  maximize; drag it against the left/right edge and pause: half of the screen; the top: maximized).
--  "tiled" in ~/.config/wsl-desktop/full/windows tiles them instead.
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
hl.env("QT_QPA_PLATFORMTHEME", "qt6ct")

hl.config({
    cursor = { no_hardware_cursors = true },                -- VMware: no hardware cursor plane
    input = { kb_layout = "us", follow_mouse = 1 },          -- the layout comes from settings.lua
    misc = { force_default_wallpaper = 0, disable_hyprland_logo = true },
    -- like on Windows: drag the edge of a window (or the gap between two) to resize it
    general = { resize_on_border = true, extend_border_grab_area = 15, hover_icon_on_border = true },
    debug = { disable_logs = false },
})
-- Windows stick to the edges of the screen and of each other while dragged, and may be moved
-- partly out of the screen, like on Windows (each setting alone: an unknown one must not stop the rest)
for _, c in ipairs({
    { general = { snap = { enabled = true, window_gap = 12, monitor_gap = 12, respect_gaps = true } } },
    { misc = { float_force_onscreen = false } },
}) do pcall(hl.config, c) end

hl.on("hyprland.start", function ()
    hl.exec_cmd(home .. "/.local/bin/larp-autofit")      -- the screen follows the LARP Full window
    hl.exec_cmd(home .. "/.local/bin/larp-clipboard")    -- clipboard shared with Windows
    hl.exec_cmd(home .. "/.local/bin/larp-bridge")       -- fast channel to the LARP Full window
    hl.exec_cmd(home .. "/.local/bin/larp-session start")   -- the rice's wallpaper, bar, widgets…
    hl.exec_cmd(home .. "/.local/bin/larp-plugins load")     -- title bars (then the config reloads)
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
hl.on("window.minimize", function (w, minimized)   -- also the taskbar of the bar (click the active window)
    if minimized == false then return end
    pcall(hide, w)
end)
-- A hidden window that gets activated (taskbar, another app) comes back to the current workspace
local function wsname(w)
    local ws = w and w.workspace
    if type(ws) == "table" then return ws.name end
    return ws
end
hl.on("window.active", function (w)
    if not (w and w.address) or wsname(w) ~= "special:hidden" then return end
    -- only when the hidden workspace is shown (an activation), not while a window is being hidden
    local sp = hl.get_active_special_workspace()
    if not (sp and wsname({ workspace = sp }) == "special:hidden") then return end
    hl.exec_cmd(home .. "/.local/bin/larp-windows bring " .. w.address)
end)

-- Title bars (hyprbars, loaded by larp-plugins): colors of the rice's [window] (the LARP Full
-- window's own title bar), buttons from right to left: close, maximize, hide.
local function hex(c, a)   -- "#0b1230" → "rgba(0b1230ff)"
    c = (c or ""):gsub("^#", "")
    if not c:match("^%x%x%x%x%x%x$") then return nil end
    return "rgba(" .. c .. (a or "ff") .. ")"
end
local function bars()
    local frame = {}
    for v in (read(larp .. "frame.conf") or ""):gmatch("%S+") do frame[#frame + 1] = v end
    local bg, fg, accent = hex(frame[1], "f2") or "rgba(0b1230f2)", hex(frame[2]) or "rgba(d9dee9ff)",
                           hex(frame[3]) or "rgba(d7b46aff)"
    local opts = {
        bar_height = 24, bar_color = bg, bar_text_font = "Inter", bar_text_size = 10,
        bar_text_weight = "medium", bar_text_align = "center", bar_padding = 8, bar_button_padding = 7,
        bar_part_of_window = true, bar_precedence_over_border = true, bar_blur = true,
        inactive_button_color = "rgba(3a4677ff)", icon_on_hover = false,   -- grey buttons: not the active window
        on_double_click = home .. "/.local/bin/larp-windows snap max",
    }
    for k, v in pairs(opts) do   -- one by one: a setting this version lacks must not stop the others
        local ok, err = pcall(hl.config, { plugin = { hyprbars = { [k] = v } } })
        if not ok then print("LARP: hyprbars " .. k .. ": " .. tostring(err)) end
    end
    if not pcall(hl.config, { plugin = { hyprbars = { col = { text = fg } } } }) then
        pcall(hl.config, { plugin = { hyprbars = { ["col.text"] = fg } } })
    end
    local w = home .. "/.local/bin/larp-windows "
    local b = hl.plugin.hyprbars.add_button
    b({ bg_color = "rgba(e8788aff)", fg_color = "rgba(0b1230ff)", size = 13, icon = "󰖭",
        action = "hyprctl dispatch 'hl.dsp.window.close()'" })
    b({ bg_color = accent, fg_color = "rgba(0b1230ff)", size = 13, icon = "󰖯", action = w .. "snap max" })
    b({ bg_color = "rgba(5dbba6ff)", fg_color = "rgba(0b1230ff)", size = 13, icon = "󰖰", action = w .. "hide" })
end
if hl.plugin and hl.plugin.hyprbars then
    local ok, err = pcall(bars)
    if not ok then print("LARP: title bars: " .. tostring(err)) end
end

-- Drag a window by its title bar against the left / right edge of the screen and pause there: it
-- takes that half of the screen; against the top: maximized. (The end of a drag cannot be seen
-- here — hyprbars keeps its clicks — so a window that moved, then rests with the pointer on an
-- edge, is the signal. Measured in the VM: tools/full-proto/verify-drag.sh.)
if _G.larp_edge_timer then pcall(function () _G.larp_edge_timer:set_enabled(false) end); _G.larp_edge_timer = nil end
do
    local last, moved, still, done = nil, 0, 0, false
    local function edge()
        local w = hl.get_active_window()
        if not (w and w.floating and w.at and w.address) then last, moved, still = nil, 0, 0; return end
        local x, y = xy(w.at)
        local key = w.address .. " " .. x .. "," .. y
        if key ~= last then            -- the window moves
            if last and last:match("^%S+") == w.address then moved = moved + 1 end
            last, still, done = key, 0, false
            return
        end
        still = still + 1
        if done or moved < 2 or still < 4 then return end   -- moved for a while, then 400 ms at rest
        local c, m = hl.get_cursor_pos(), hl.get_monitor_at_cursor()
        if not (c and m) then return end
        local cx, cy = xy(c)
        local s = (m.scale and m.scale > 0) and m.scale or 1
        local side
        if cx <= m.x + 3 then side = "left"
        elseif cx >= m.x + m.width / s - 4 then side = "right"
        elseif cy <= m.y + 3 then side = "maxon" end
        done, moved = true, 0
        if side then hl.exec_cmd(home .. "/.local/bin/larp-windows snap " .. side) end
    end
    local ok, t = pcall(hl.timer, function () pcall(edge) end, { timeout = 100, type = "repeat" })
    _G.larp_edge_timer = ok and t or nil
end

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
local lw = home .. "/.local/bin/larp-windows "
hl.bind(mod .. " + left",  hl.dsp.exec_cmd(lw .. "snap left"))
hl.bind(mod .. " + right", hl.dsp.exec_cmd(lw .. "snap right"))
hl.bind(mod .. " + up",    hl.dsp.exec_cmd(lw .. "snap max"))
hl.bind(mod .. " + down",  hl.dsp.exec_cmd(lw .. "snap restore"))
hl.bind(mod .. " + G",     hl.dsp.exec_cmd(lw .. "arrange"))
hl.bind(mod .. " + Tab",   function () hl.dispatch(hl.dsp.window.cycle_next()); hl.dispatch(hl.dsp.window.bring_to_top()) end)
hl.bind(mod .. " + SHIFT + H", hl.dsp.exec_cmd(home .. "/.local/bin/larp-windows restore"))
hl.bind(mod .. " + T", hl.dsp.exec_cmd(home .. "/.local/bin/larp-windows mode toggle"))
hl.bind(mod .. " + C", hl.dsp.exec_cmd(home .. "/.local/bin/larp-menu clipboard"))
hl.bind("Print", hl.dsp.exec_cmd("hyprshot -m region -o " .. home .. "/Pictures"))
hl.bind("SHIFT + Print", hl.dsp.exec_cmd("hyprshot -m output -o " .. home .. "/Pictures"))
hl.bind(mod .. " + M", hl.dsp.exec_cmd("hyprctl dispatch 'hl.dsp.exit()'"))
hl.bind(mod .. " + V", hl.dsp.window.float({ action = "toggle" }))
hl.bind(mod .. " + CTRL + left",  hl.dsp.focus({ direction = "left" }))
hl.bind(mod .. " + CTRL + right", hl.dsp.focus({ direction = "right" }))
hl.bind(mod .. " + CTRL + up",    hl.dsp.focus({ direction = "up" }))
hl.bind(mod .. " + CTRL + down",  hl.dsp.focus({ direction = "down" }))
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
