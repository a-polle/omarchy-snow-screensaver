#!/bin/bash
# Remove the snow screensaver segment. Log in again afterwards.
set -euo pipefail
rm -f "$HOME/.config/uwsm/env.d/60-omarchy-snow-screensaver"
rm -rf "$HOME/.local/share/omarchy-snow-screensaver"
echo "Removed. Log out and back in to return to the stock screensaver."
