#!/usr/bin/env python3
"""Long-running VPN status feed for the Quickshell bar.

Reuses the launcher's VPN backend so the bar and launcher agree on what is
connected. Prints a JSON object only when the state changes.
"""

import json
import os
import subprocess
import time

HOME = os.path.expanduser("~")
VPN_HELPER = os.path.join(HOME, ".config/quickshell/launcher/scripts/vpn.sh")
INTERVAL = 3  # seconds between checks


def vpn_status():
    """None means the check failed; keep showing the last known state."""
    try:
        out = subprocess.check_output(
            ["bash", VPN_HELPER, "status"],
            stderr=subprocess.DEVNULL,
            timeout=5,
            text=True,
        )
        data = json.loads(out)
        return {
            "connected": bool(data.get("connected")),
            "active": data.get("active", ""),
        }
    except Exception:
        return None


def main():
    last = None
    while True:
        current = vpn_status()
        if current is not None and current != last:
            print(json.dumps(current), flush=True)
            last = current
        time.sleep(INTERVAL)


if __name__ == "__main__":
    main()
