#!/usr/bin/env bash
# shellcheck shell=bash
# Component rofi (LARP Full) — launcher and menus (assets/rofi/config.rasi)
# Configuration: the rice's assets/rofi/ (linked as ~/.config/rofi, live with rice dev).
component_install() { pacman_install rofi; }
component_setup() {
  link_config rofi "$1"
}
