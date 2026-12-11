#!/bin/bash
# Install the snow screensaver segment for the current user.
# Nothing outside your home directory is changed.
set -euo pipefail
SRC=$(cd "$(dirname "$0")" && pwd)
DEST="$HOME/.local/share/omarchy-snow-screensaver"
ENVD="$HOME/.config/uwsm/env.d/60-omarchy-snow-screensaver"

command -v qs >/dev/null || { echo "Quickshell (qs) not found. Is this Omarchy?" >&2; exit 1; }
[[ -x /usr/lib/omarchy-screensaver/omarchy-screensaver ]] || { echo "Omarchy's screensaver was not found." >&2; exit 1; }

mkdir -p "$DEST/bin" "$(dirname "$ENVD")"
install -m 644 "$SRC/shell.qml" "$DEST/shell.qml"
install -m 755 "$SRC/bin/omarchy-launch-screensaver" "$DEST/bin/omarchy-launch-screensaver"
cat > "$ENVD" <<'ENV'
# Screensaver rotation adds the snow scene (~/.local/share/omarchy-snow-screensaver).
# Delete this file and log in again to go back to the stock screensaver only.
case ":$PATH:" in *":$HOME/.local/share/omarchy-snow-screensaver/bin:"*) ;; *) export PATH="$HOME/.local/share/omarchy-snow-screensaver/bin:$PATH" ;; esac
ENV
echo "Installed. Log out and back in to add snow to the screensaver rotation."
echo "Preview now: $DEST/bin/omarchy-launch-screensaver force   (move the mouse to stop)"
