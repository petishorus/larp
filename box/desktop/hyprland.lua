-- =============================================================================================
--  Nakaniwa — protected base of the Hyprland config (installed as ~/.config/hypr/hyprland.lua)
--  Written by Nakaniwa: changes here are lost at the next update. The look belongs to the rice
--  (rice apply <id>); your own settings (mouse…) go in ~/.config/nakaniwa/full/settings.lua.
--  The keyboard layout is not Hyprland's: the window's keys come through naka-stream's virtual
--  keyboard, whose keymap wins (Windows' layout, or the one chosen in Settings > Keyboard).
--
--  What stays here, whatever the rice: the screen that follows the Nakaniwa window, Nakaniwa's helpers
--  (window size, clipboard, bridge to Windows), and these shortcuts
--  (Super, or Alt when Windows keeps the Super key):
--    Super+Enter terminal · Alt+F2, Super+R, Alt+D apps · Super+Escape Nakaniwa menu · Super+Q close · Super+H hide
--    Super+Shift+H hidden windows · Super+V free/tiled window · Super+T free/tiled windows (all)
--    Super+Left/Right half of the screen · Super+Up maximize · Super+Down back / hide
--    Super+G arrange the windows · Super+D show the desktop · Super+Tab, Alt+Tab next window
--    Super+F11 full screen
--    Super+1…9 workspace · Super+Shift+1…9 move to workspace · Super+M notifications, calendar · Super+Shift+M leave
--    Super+left/right mouse drag / resize · window edges: resize · Print: screenshot of a zone
--    Super+C: clipboard history
--  Windows are free by default, like on Windows: they open floating and centered, with a title bar
--  (the hyprbars plugin, built by naka-plugins: hide, maximize, close; drag it; double-click to
--  maximize; drop it on the left/right edge: half of the screen; on the top: maximized).
--  "tiled" in ~/.config/nakaniwa/full/windows tiles them instead.
--  A rice adds its own shortcuts (other keys) in assets/hypr/rice.lua. See decision 0013.
-- =============================================================================================
local home = os.getenv("HOME")
local nakaniwa = home .. "/.config/nakaniwa/full/"

-- The screen follows the Nakaniwa window (naka-autofit, naka-bridge): the last size they set is
-- loaded again on every reload, so applying a rice does not change the resolution or the scale.
hl.monitor({ output = "", mode = "preferred", position = "auto", scale = 1 })
do
    local m = home .. "/.cache/nakaniwa/full/monitor.lua"
    local f = io.open(m, "r")
    if f then f:close(); pcall(require, m) end
end

hl.env("XCURSOR_SIZE", "24")
hl.env("HYPRCURSOR_SIZE", "24")
hl.env("QT_QPA_PLATFORMTHEME", "qt6ct")
-- Nakaniwa on WSL (Mesa d3d12): GL programs reach Hyprland through the CPU (Mesa cannot hand d3d12
-- buffers over), so GTK 4 (Ghostty) draws its window with cairo straight into shared memory: one
-- GPU upload and one read-back less per frame, ~8 ms less from key to screen in Ghostty.
if os.getenv("GALLIUM_DRIVER") == "d3d12" then hl.env("GSK_RENDERER", "cairo") end

hl.config({
    cursor = { no_hardware_cursors = true },                -- VMware: no hardware cursor plane
    -- like Ubuntu: a click gives the keyboard to a window, the wheel scrolls the one under the pointer
    input = { follow_mouse = 2 },        -- no kb_layout: a virtual keyboard keeps its own keymap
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
    -- no "Hyprland updated" window on the first start of a new instance (Nakaniwa pins the version)
    { ecosystem = { no_update_news = true, no_donation_nag = true } },
}) do pcall(hl.config, c) end

hl.on("hyprland.start", function ()
    hl.exec_cmd(home .. "/.local/bin/naka-autofit")      -- the screen follows the Nakaniwa window
    hl.exec_cmd(home .. "/.local/bin/naka-clipboard")    -- clipboard shared with Windows
    hl.exec_cmd(home .. "/.local/bin/naka-bridge")       -- fast channel to the Nakaniwa window
    hl.exec_cmd(home .. "/.local/bin/naka-session start")   -- the rice's wallpaper, bar, widgets…
    hl.exec_cmd(home .. "/.local/bin/naka-plugins load")     -- title bars (then the config reloads)
    hl.exec_cmd(home .. "/.local/bin/naka-edges")            -- drop a window on a screen edge
    hl.exec_cmd("systemctl --user start hyprpolkitagent.service")   -- password prompts of apps
    hl.exec_cmd("wl-paste --type text --watch cliphist store")  -- clipboard history (Super+C)
end)

-- The bar takes its edge of the screen before the docks and panels, whatever starts first: when
-- waybar reloads (rice dev) it comes back last, and would start beside the dock. A rice that wants
-- it otherwise gives its own layer an order above 1.
pcall(hl.layer_rule, { name = "naka-bar-first", match = { namespace = "^waybar$" }, order = 1 })
-- A new wallpaper covers the old one at once (naka-session wallpaper): faded, the old one would
-- come back on top for a moment when it closes.
pcall(hl.layer_rule, { name = "naka-wallpaper", match = { namespace = "^wallpaper$" }, no_anim = true })

-- Free windows: floating, centered on the screen, never bigger than it ------------------------
local function read(path)
    local f = io.open(path, "r"); if not f then return nil end
    local v = f:read("l"); f:close(); return v
end
local free = read(nakaniwa .. "windows") ~= "tiled"
hl.window_rule({ name = "naka-free-windows", match = { class = ".*" }, float = true, enabled = free })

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
    local x, y = math.floor(mx + (mw - ww) / 2), math.floor(my + top + (mh - top - wh) / 2)
    if w.title == "Nakaniwa Calendar" or w.class == "naka-calendar" then
        y = my + top + 34                                  -- under the clock
    else
        -- cascade: each new window a step lower right than the last one, not exactly on top of it
        local n = 0
        local ok, list = pcall(hl.get_workspace_windows, hl.get_active_workspace())
        if ok and type(list) == "table" then n = #list - 1 end
        local step = (n % 6) * 32
        x, y = math.min(x + step, math.floor(mx + mw - ww)), math.min(y + step, math.floor(my + mh - wh))
    end
    hl.dispatch(hl.dsp.window.move({ x = x, y = y, window = target }))
end
hl.on("window.open", function (w)
    if free then pcall(place, w) end
end)

-- Hide a window (its minimize button, Super+H) and bring it back (bar, Nakaniwa menu, Super+Shift+H)
local function hide(w)
    local target = w and w.address and ("address:" .. w.address) or nil
    hl.dispatch(hl.dsp.window.tag({ tag = "+hidden", window = target }))
    hl.dispatch(hl.dsp.window.move({ workspace = "special:hidden", follow = false, window = target }))
end
hl.on("window.minimize", function (w, minimized)   -- also the taskbar of the bar (click the active window)
    if minimized == false then return end
    pcall(hide, w)
end)
-- The desktop dots of the bar follow the desktops and their windows (waybar signal 8)
for _, ev in ipairs({ "workspace.active", "window.open", "window.close", "window.move_to_workspace" }) do
    pcall(hl.on, ev, function () hl.exec_cmd("pkill -RTMIN+8 waybar") end)
end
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
    hl.exec_cmd(home .. "/.local/bin/naka-windows bring " .. w.address)
end)

-- Title bars (hyprbars, loaded by naka-plugins): colors of the rice's [window] (the Nakaniwa
-- window's own title bar), buttons from right to left: close, maximize, hide.
local function hex(c, a)   -- "#0b1230" → "rgba(0b1230ff)"
    c = (c or ""):gsub("^#", "")
    if not c:match("^%x%x%x%x%x%x$") then return nil end
    return "rgba(" .. c .. (a or "ff") .. ")"
end
local function bars()
    local frame = {}
    for v in (read(nakaniwa .. "frame.conf") or ""):gmatch("%S+") do frame[#frame + 1] = v end
    local bg, fg, accent = hex(frame[1], "f2") or "rgba(0b1230f2)", hex(frame[2]) or "rgba(d9dee9ff)",
                           hex(frame[3]) or "rgba(d7b46aff)"
    local opts = {
        bar_height = 24, bar_color = bg, bar_text_font = "Inter", bar_text_size = 10,
        bar_text_weight = "medium", bar_text_align = "center", bar_padding = 8, bar_button_padding = 7,
        bar_part_of_window = true, bar_precedence_over_border = true, bar_blur = true,
        inactive_button_color = "rgba(3a4677ff)", icon_on_hover = false,   -- grey buttons: not the active window
        on_double_click = home .. "/.local/bin/naka-windows snap max --cursor",
    }
    for k, v in pairs(opts) do   -- one by one: a setting this version lacks must not stop the others
        local ok, err = pcall(hl.config, { plugin = { hyprbars = { [k] = v } } })
        if not ok then print("Nakaniwa: hyprbars " .. k .. ": " .. tostring(err)) end
    end
    if not pcall(hl.config, { plugin = { hyprbars = { col = { text = fg } } } }) then
        pcall(hl.config, { plugin = { hyprbars = { ["col.text"] = fg } } })
    end
    local w = home .. "/.local/bin/naka-windows "
    local b = hl.plugin.hyprbars.add_button
    b({ bg_color = "rgba(e8788aff)", fg_color = "rgba(0b1230ff)", size = 13, icon = "󰖭",
        action = w .. "close --cursor" })
    b({ bg_color = accent, fg_color = "rgba(0b1230ff)", size = 13, icon = "󰖯", action = w .. "snap max --cursor" })
    b({ bg_color = "rgba(5dbba6ff)", fg_color = "rgba(0b1230ff)", size = 13, icon = "󰖰", action = w .. "hide --cursor" })
end
if hl.plugin and hl.plugin.hyprbars then
    local ok, err = pcall(bars)
    if not ok then print("Nakaniwa: title bars: " .. tostring(err)) end
end

-- Drop a window on the left / right edge of the screen: half of it; on the top: maximized
-- (naka-edges, started below: it sees the end of a drag, which this config cannot)
if _G.naka_edge_timer then pcall(function () _G.naka_edge_timer:set_enabled(false) end); _G.naka_edge_timer = nil end

local run = home .. "/.local/bin/naka-run "
for _, m in ipairs({ "SUPER", "ALT" }) do
    hl.bind(m .. " + RETURN", hl.dsp.exec_cmd(run .. "terminal"))
    if m == "ALT" then hl.bind(m .. " + D", hl.dsp.exec_cmd(run .. "launcher")) end   -- Super+D: the desktop (Ubuntu)
    hl.bind(m .. " + F11", hl.dsp.exec_cmd(home .. "/.local/bin/naka-bridge notify fullscreen"))
    hl.bind(m .. " + Escape", hl.dsp.exec_cmd(home .. "/.local/bin/naka-menu"))
end
local mod = "SUPER"
hl.bind(mod .. " + Q", hl.dsp.window.close())
hl.bind(mod .. " + H", function () pcall(hide, hl.get_active_window()) end)
local lw = home .. "/.local/bin/naka-windows "
hl.bind(mod .. " + left",  hl.dsp.exec_cmd(lw .. "snap left"))
hl.bind(mod .. " + right", hl.dsp.exec_cmd(lw .. "snap right"))
hl.bind(mod .. " + up",    hl.dsp.exec_cmd(lw .. "snap max"))
hl.bind(mod .. " + down",  hl.dsp.exec_cmd(lw .. "snap restore"))
hl.bind(mod .. " + G",     hl.dsp.exec_cmd(lw .. "arrange"))
hl.bind(mod .. " + D", hl.dsp.exec_cmd(lw .. "desktop"))              -- show the desktop / bring the windows back (Ubuntu)
hl.bind(mod .. " + R", hl.dsp.exec_cmd(run .. "launcher"))             -- the launcher: Super+R (Windows), Alt+F2 (Ubuntu)
hl.bind("ALT + F2", hl.dsp.exec_cmd(run .. "launcher"))
hl.bind(mod .. " + Tab",   function () hl.dispatch(hl.dsp.window.cycle_next()); hl.dispatch(hl.dsp.window.bring_to_top()) end)
hl.bind(mod .. " + SHIFT + H", hl.dsp.exec_cmd(home .. "/.local/bin/naka-windows restore"))
hl.bind(mod .. " + T", hl.dsp.exec_cmd(home .. "/.local/bin/naka-windows mode toggle"))
hl.bind(mod .. " + C", hl.dsp.exec_cmd(home .. "/.local/bin/naka-menu clipboard"))
-- Ubuntu's shortcuts: Super alone = Activities, Super+A = the apps, Super+S = quick settings,
-- Super+E = files, Ctrl+Alt+T = terminal, Alt+F4 = close, Super+Page Up / Page Down and
-- Ctrl+Alt+Left / Right = the previous / next desktop (with Shift: take the window along).
-- The views come from the rice (naka-run falls back on the launcher and the Nakaniwa menu).
hl.bind(mod .. " + Super_L", hl.dsp.exec_cmd(run .. "overview"), { release = true })
hl.bind(mod .. " + A", hl.dsp.exec_cmd(run .. "apps"))
hl.bind(mod .. " + S", hl.dsp.exec_cmd(run .. "settings"))
hl.bind(mod .. " + E", hl.dsp.exec_cmd(run .. "files"))
hl.bind("CTRL + ALT + T", hl.dsp.exec_cmd(run .. "terminal"))
hl.bind("ALT + F4", hl.dsp.window.close())
-- Alt+Tab / Alt+Shift+Tab: the rice's window switcher (the base: GNOME's, with the pictures of the
-- windows; the rice sets _G.naka_switcher = true), else the next / previous window, brought up
local alt_switching = false
local function alt_tab(next)
    if _G.naka_switcher or _G.larp_switcher then   -- larp_…: a rice from before 3.0.0
        alt_switching = true
        hl.dispatch(hl.dsp.global("quickshell:switcher-" .. (next and "next" or "prev")))
    else
        hl.dispatch(hl.dsp.window.cycle_next(next and nil or { next = false })); hl.dispatch(hl.dsp.window.bring_to_top())
    end
end
hl.bind("ALT + Tab", function () alt_tab(true) end)
hl.bind("ALT + SHIFT + Tab", function () alt_tab(false) end)
-- Alt let go: the switcher goes to the chosen window. Watched here rather than with a release bind
-- on Alt (which may not fire once Tab was pressed): (xkb key code, ?, pressed); 64 = Alt_L, 108 = Alt_R
pcall(hl.on, "input.keyboard.key", function (code, _, pressed)
    if alt_switching and (code == 64 or code == 108) and (pressed == 0 or pressed == false) then
        alt_switching = false
        hl.dispatch(hl.dsp.global("quickshell:switcher-commit"))
    end
end)
for _, k in ipairs({ { mod .. " + Prior", mod .. " + Next" }, { "CTRL + ALT + left", "CTRL + ALT + right" } }) do
    hl.bind(k[1], hl.dsp.focus({ workspace = "r-1" }))
    hl.bind(k[2], hl.dsp.focus({ workspace = "r+1" }))
    hl.bind("SHIFT + " .. k[1], hl.dsp.window.move({ workspace = "r-1" }))
    hl.bind("SHIFT + " .. k[2], hl.dsp.window.move({ workspace = "r+1" }))
end
-- Print like Ubuntu: into ~/Pictures/Screenshots and the clipboard; Alt+Print: the active window
hl.bind("Print", hl.dsp.exec_cmd("hyprshot -m region -o " .. home .. "/Pictures/Screenshots"))
hl.bind("SHIFT + Print", hl.dsp.exec_cmd("hyprshot -m output -o " .. home .. "/Pictures/Screenshots"))
hl.bind("ALT + Print", hl.dsp.exec_cmd("hyprshot -m window -m active -o " .. home .. "/Pictures/Screenshots"))
-- Super+M shows the notifications on Ubuntu (the date menu of the clock: naka-run calendar);
-- leaving the desktop is Super+Shift+M
hl.bind(mod .. " + M", hl.dsp.exec_cmd(run .. "calendar"))
hl.bind(mod .. " + SHIFT + M", hl.dsp.exec_cmd("hyprctl dispatch 'hl.dsp.exit()'"))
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

-- Your settings (mouse, focus…), then the rice. Errors there do not break the base.
_G.naka_switcher, _G.larp_switcher = nil, nil   -- a rice with a window switcher sets it again (Alt+Tab above)
for _, f in ipairs({ nakaniwa .. "settings.lua", nakaniwa .. "rice.lua" }) do
    local file = io.open(f, "r")
    if file then
        file:close()
        local ok, err = pcall(require, f)
        if not ok then print("Nakaniwa: " .. f .. ": " .. tostring(err)) end
    end
end
-- Animations off in Settings (GNOME's "Reduce motion"): over what the rice chose
if _G.naka_animations == false then pcall(hl.config, { animations = { enabled = false } }) end
