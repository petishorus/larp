# 0006 — Widgets: a tested eww kit to assemble, and an eww lint

**Status:** accepted (1.4.0, 2026-11-25)

## Context

"unixporn"-style rices rely on widgets (bars, cards, gauges). eww 0.6 (X11) is powerful but full
of traps that cost hours, for people and for AI models — all met while making the `mushoku` rice:

- `eww.scss` is **GTK3 CSS**: one unsupported property (`line-height`, `display`, `gap`, `width`,
  `transform`, negative margins, `#rrggbbaa`…) silently **disables the whole file**;
- a label styled with `letter-spacing` is **cut with "…"** unless `:show-truncated false`;
- a window name is also a CSS class: `defwindow dock` + `.dock {…}` styles the whole window
  (double frame);
- right-anchored windows overflow unless `x = 0` and the margin is inside;
- a horizontal widget makes a narrow vertical bar grow over its neighbours;
- `eww reload` keeps renamed or removed windows on screen (ghost widgets).

## Decision

- **`linux/eww-kit/`**: ready-made widgets proven on screen (bar pieces, workspaces, clock — also
  vertical —, system line, power menu with double-click for dangerous actions, cards, rings, gauges,
  big clock, weather, calendar, processes, network, dock, launch cards), themed by a few `$kit-…`
  colors. `rice kit <name>` copies or updates it; `rice new <name> --widgets` starts from a layout
  that uses it (and hides the default panel and dock).
- **`rice check` lints eww**: rejected CSS, cut labels, window/class clashes, unbalanced
  parentheses, missing windows, scripts, includes, imports, backticks added by chat apps.
- **`rice dev`** closes every eww window before each reload and reopens exactly `[eww] open`.

## Consequences

- A rich rice is assembled, not written from scratch — the key to letting small models (Sonnet,
  free accounts) build complete rices ([0007](0007-working-with-ai.md)).
