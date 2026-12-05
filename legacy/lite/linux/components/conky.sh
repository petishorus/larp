#!/usr/bin/env bash
# shellcheck shell=bash
# Component conky (Ubuntu packages)
component_install() { apt_install --no-install-recommends conky-all; }
