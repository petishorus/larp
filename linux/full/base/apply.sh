#!/usr/bin/env bash
# Jade & Tide everywhere: the wallpaper (LARP's own, decision 0012) and the colors of GTK apps
# (GTK 3 with adw-gtk3, GTK 4 / libadwaita: Thunar, Mousepad, Ghostty's title bar, dialogs, Firefox).
set_wallpaper "$WSLD_ROOT/assets/wallpapers/larp-jade-tide.jpg"

jade_tide_css() {
  cat <<'CSS'
/* Jade & Tide — written by the LARP Full rice "base" (rice apply base); removed by another rice */
@define-color accent_color #d7b46a;
@define-color accent_bg_color #c9a456;
@define-color accent_fg_color #0b1230;
@define-color destructive_color #e8788a;
@define-color destructive_bg_color #c95f72;
@define-color destructive_fg_color #ffffff;
@define-color success_color #5dbba6;
@define-color success_bg_color #3f9c88;
@define-color warning_color #f2dca0;
@define-color error_color #e8788a;
@define-color window_bg_color #0d1330;
@define-color window_fg_color #d9dee9;
@define-color view_bg_color #0b1230;
@define-color view_fg_color #d9dee9;
@define-color headerbar_bg_color #0b1230;
@define-color headerbar_fg_color #d9dee9;
@define-color headerbar_border_color #1a2350;
@define-color headerbar_backdrop_color #0d1330;
@define-color headerbar_shade_color rgba(0, 0, 0, 0.36);
@define-color sidebar_bg_color #0f1638;
@define-color sidebar_fg_color #d9dee9;
@define-color sidebar_backdrop_color #0f1638;
@define-color secondary_sidebar_bg_color #0d1330;
@define-color card_bg_color #141c45;
@define-color card_fg_color #d9dee9;
@define-color dialog_bg_color #141c45;
@define-color dialog_fg_color #d9dee9;
@define-color popover_bg_color #141c45;
@define-color popover_fg_color #d9dee9;
@define-color thumbnail_bg_color #141c45;
@define-color shade_color rgba(0, 0, 0, 0.36);
CSS
}
for v in gtk-3.0 gtk-4.0; do
  mkdir -p "$CFG/$v"
  jade_tide_css > "$CFG/$v/gtk.css"
  managed "$CFG/$v/gtk.css"
done
