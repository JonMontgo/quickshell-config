#!/usr/bin/env bash
# Toggle the Quickshell launcher, starting it first if needed.
# Usage: toggle.sh [toggle|openApps|openVpn|openOp|openWindows|close]
set -uo pipefail

CONFIG="${HOME}/.config/quickshell/launcher/shell.qml"
ACTION="${1:-toggle}"

if qs ipc -p "$CONFIG" call launcher "$ACTION" >/dev/null 2>&1; then
  exit 0
fi

# Start the shell if it isn't running yet, then retry.
qs -p "$CONFIG" -d >/dev/null 2>&1 || true
for _ in $(seq 1 20); do
  if qs ipc -p "$CONFIG" call launcher "$ACTION" >/dev/null 2>&1; then
    exit 0
  fi
  sleep 0.15
done

exit 1
