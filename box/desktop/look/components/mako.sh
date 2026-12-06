#!/usr/bin/env bash
# shellcheck shell=bash
# Component mako (LARP Full) — notifications (assets/mako/config)
# Configuration: the rice's assets/mako/ (linked as ~/.config/mako, live with rice dev).
component_install() { pacman_install mako; }
component_setup() {
  link_config mako "$1"
  autostart mako mako
}
