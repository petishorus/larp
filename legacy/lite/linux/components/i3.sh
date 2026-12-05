#!/usr/bin/env bash
# shellcheck shell=bash
# Component i3 (Ubuntu packages)
component_install() { apt_install --no-install-recommends i3-wm i3status; }
