#!/usr/bin/env python3
"""Long-running Hyprland status feed for the Quickshell bar.

Prints one JSON object every 500 ms on stdout.

Urgency hints ("this window wants attention", e.g. clicking a link that opens
in a browser sitting on another workspace) are read from Hyprland's IPC event
socket and reported per workspace until that workspace is focused.
"""

import glob
import json
import os
import socket
import subprocess
import threading
import time

# Shared between the event listener thread and the polling loop.
_state_lock = threading.Lock()
_urgent = set()  # workspace ids with a pending attention hint
_active_workspace = -1
_submap = "default"


def hyprctl(*args):
    try:
        out = subprocess.check_output(
            ["hyprctl", "-j", *args],
            stderr=subprocess.DEVNULL,
            timeout=2,
            text=True,
        )
        return json.loads(out) if out.strip() else None
    except Exception:
        return None


def hyprctl_raw(*args):
    try:
        return subprocess.check_output(
            ["hyprctl", *args],
            stderr=subprocess.DEVNULL,
            timeout=2,
            text=True,
        ).strip()
    except Exception:
        return ""


# --------------------------------------------------------------- event socket


def event_socket_path():
    signature = os.environ.get("HYPRLAND_INSTANCE_SIGNATURE", "")
    runtime = os.environ.get("XDG_RUNTIME_DIR") or f"/run/user/{os.getuid()}"
    if signature:
        path = os.path.join(runtime, "hypr", signature, ".socket2.sock")
        if os.path.exists(path):
            return path
    # Fallback for processes started without the Hyprland environment.
    candidates = glob.glob(os.path.join(runtime, "hypr", "*", ".socket2.sock"))
    return max(candidates, key=os.path.getmtime) if candidates else None


def workspace_for_window(address):
    if not address.startswith("0x"):
        address = "0x" + address
    for client in hyprctl("clients") or []:
        if client.get("address") == address:
            return (client.get("workspace") or {}).get("id", 0)
    return 0


def handle_event(line):
    global _submap
    name, _, payload = line.partition(">>")
    if name == "submap":
        with _state_lock:
            _submap = payload.strip() or "default"
        return
    if name != "urgent":
        return
    wid = workspace_for_window(payload.strip())
    if wid <= 0:
        return
    with _state_lock:
        # A hint on the workspace already in front of you is pointless.
        if wid != _active_workspace:
            _urgent.add(wid)


def watch_events():
    while True:
        path = event_socket_path()
        if not path:
            time.sleep(2)
            continue
        try:
            with socket.socket(socket.AF_UNIX, socket.SOCK_STREAM) as sock:
                sock.connect(path)
                buffer = b""
                while True:
                    chunk = sock.recv(4096)
                    if not chunk:
                        break
                    buffer += chunk
                    while b"\n" in buffer:
                        line, _, buffer = buffer.partition(b"\n")
                        handle_event(line.decode("utf-8", "replace"))
        except Exception:
            pass
        # Hyprland restarted or the socket dropped: reconnect.
        time.sleep(1)


# ------------------------------------------------------------------- polling


def main():
    global _active_workspace, _submap

    _submap = hyprctl_raw("submap") or "default"
    threading.Thread(target=watch_events, daemon=True).start()

    while True:
        workspaces_raw = hyprctl("workspaces") or []
        monitors_raw = hyprctl("monitors") or []
        active_workspace = hyprctl("activeworkspace") or {}
        active_window = hyprctl("activewindow") or {}

        active_id = active_workspace.get("id", -1)
        monitors = {}
        for monitor in monitors_raw:
            mname = monitor.get("name")
            if not mname:
                continue
            m_active = (monitor.get("activeWorkspace") or {}).get("id", -1)
            monitors[mname] = {
                "active_workspace": m_active,
                "focused": bool(monitor.get("focused", False)),
            }

        with _state_lock:
            # Focusing a workspace dismisses its hint, like Waybar did.
            _urgent.discard(active_id)
            _active_workspace = active_id
            urgent = set(_urgent)
            submap = _submap

        workspaces = []
        for workspace in workspaces_raw:
            wid = workspace.get("id", 0)
            if wid <= 0:
                continue
            workspaces.append(
                {
                    "id": wid,
                    "name": workspace.get("name", str(wid)),
                    "monitor": workspace.get("monitor", ""),
                    "windows": workspace.get("windows", 0),
                    "urgent": wid in urgent,
                }
            )
        workspaces.sort(key=lambda w: w["id"])

        # Forget hints for workspaces that no longer exist.
        with _state_lock:
            _urgent.intersection_update(w["id"] for w in workspaces)

        active = {
            "address": active_window.get("address", ""),
            "title": active_window.get("title", ""),
            "class": active_window.get("class", ""),
            "workspace_id": (active_window.get("workspace") or {}).get("id", -1),
        }

        print(
            json.dumps(
                {
                    "active_workspace": active_id,
                    "monitors": monitors,
                    "workspaces": workspaces,
                    "active": active,
                    "submap": submap,
                }
            ),
            flush=True,
        )
        time.sleep(0.5)


if __name__ == "__main__":
    main()
