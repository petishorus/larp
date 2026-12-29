-- Hyprland settings of this rice that [hyprland] in rice.toml does not cover (Lua, Hyprland 0.57).
-- Loaded after Nakaniwa's protected base: never hl.monitor or kb_layout here, and keep the base
-- shortcuts (Super+Enter, D, Q, V, M, F11, arrows, 1-9) — add yours on other keys.
-- Saved = shown at once with rice dev. Reference: https://wiki.hypr.land

-- Animations (curves and styles):
-- hl.curve("smooth", { type = "bezier", points = { {0.25, 1}, {0.5, 1} } })
-- hl.animation({ leaf = "windowsIn", enabled = true, speed = 4, bezier = "smooth", style = "popin 85%" })

-- A shortcut of your own:
-- hl.bind("SUPER + B", hl.dsp.exec_cmd("firefox"))

-- Window rules and every other option: the Lua pages of https://wiki.hypr.land
