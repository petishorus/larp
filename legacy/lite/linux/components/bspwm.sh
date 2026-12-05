#!/usr/bin/env bash
# shellcheck shell=bash
# Component bspwm (Ubuntu packages)
component_install() { apt_install --no-install-recommends bspwm sxhkd; }
