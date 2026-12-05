#!/usr/bin/env bash
# shellcheck shell=bash
# Component wofi (LARP Full) — launcher (assets/wofi/config + style.css)
# Configuration: the rice's assets/wofi/ (linked as ~/.config/wofi, live with rice dev).
component_install() { pacman_install wofi; }
component_setup() {
  link_config wofi "$1"
}
