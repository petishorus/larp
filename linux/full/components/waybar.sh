#!/usr/bin/env bash
# shellcheck shell=bash
# Component waybar (LARP Full) — status bar (assets/waybar/config.jsonc + style.css)
# Configuration: the rice's assets/waybar/ (linked as ~/.config/waybar, live with rice dev).
component_install() { pacman_install waybar; }
component_setup() {
  link_config waybar "$1"
  autostart waybar waybar
}
