#!/usr/bin/env bash
set -euo pipefail

# Skip lock if VLC is actively playing
if playerctl -p vlc status 2>/dev/null | grep -q "Playing"; then
  exit 0
fi

# Skip lock if Zoom is running (likely in a meeting)
if pgrep -x "zoom" > /dev/null 2>&1; then
  exit 0
fi

hyprlock
