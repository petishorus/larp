#!/usr/bin/env bash
# shellcheck shell=bash
# Component dunst (LARP Full) — notifications (assets/dunst/dunstrc)
# Configuration: the rice's assets/dunst/ (linked as ~/.config/dunst, live with rice dev).
component_install() { pacman_install dunst; }
component_setup() {
  link_config dunst "$1"
  autostart dunst dunst
}
