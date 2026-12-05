#!/usr/bin/env bash
# shellcheck shell=bash
# Component swaync (LARP Full) — notification center (assets/swaync/config.json + style.css)
# Configuration: the rice's assets/swaync/ (linked as ~/.config/swaync, live with rice dev).
component_install() { pacman_install swaync; }
component_setup() {
  link_config swaync "$1"
  autostart swaync swaync
}
