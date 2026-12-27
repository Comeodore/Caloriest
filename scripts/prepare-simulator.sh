#!/bin/zsh
# Starts a simulator, waits until it is ready, and makes its keyboard show on the screen.
# Usage: scripts/prepare-simulator.sh <udid>
set -eu
udid="$1"
xcrun simctl boot "$udid" 2>/dev/null || true
xcrun simctl bootstatus "$udid" > /dev/null
# Without this a simulator that sees the Mac's keyboard may hide its own, and every test that needs it fails.
xcrun simctl spawn "$udid" defaults write com.apple.keyboard.preferences AutomaticMinimizationEnabled -bool false
