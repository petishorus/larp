#!/usr/bin/env bash
# shellcheck shell=bash
# Component fuzzel (LARP Full) — launcher (assets/fuzzel/fuzzel.ini)
# Configuration: the rice's assets/fuzzel/ (linked as ~/.config/fuzzel, live with rice dev).
component_install() { pacman_install fuzzel; }
component_setup() {
  link_config fuzzel "$1"
}
