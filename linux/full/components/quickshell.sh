#!/usr/bin/env bash
# shellcheck shell=bash
# Component quickshell (LARP Full) — QtQuick desktop shells, bars, widgets (assets/quickshell/shell.qml)
# Configuration: the rice's assets/quickshell/ (linked as ~/.config/quickshell, live with rice dev).
component_install() { pacman_install quickshell; }
component_setup() {
  link_config quickshell "$1"
  autostart quickshell qs
}
