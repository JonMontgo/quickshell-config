#!/usr/bin/env python3
"""Long-running status feed for the Quickshell bar.

Prints one JSON object per second on stdout.
"""

import glob
import json
import os
import subprocess
import time


def read_file(path, default=""):
    try:
        with open(path, "r", encoding="utf-8", errors="replace") as f:
            return f.read().strip()
    except Exception:
        return default


def read_int(path, default=0):
    try:
        return int(read_file(path))
    except Exception:
        return default


def run(cmd, timeout=3):
    try:
        return subprocess.check_output(
            cmd, stderr=subprocess.DEVNULL, timeout=timeout, text=True
        )
    except Exception:
        return ""


def read_cpu_times():
    times = {}
    try:
        with open("/proc/stat", "r", encoding="utf-8") as f:
            for line in f:
                if not line.startswith("cpu"):
                    break
                parts = line.split()
                name = parts[0]
                nums = [int(x) for x in parts[1:]]
                total = sum(nums[:8])
                idle = nums[3] + (nums[4] if len(nums) > 4 else 0)
                times[name] = (total, idle)
    except Exception:
        pass
    return times


def cpu_usage(prev, cur):
    usage = {}
    for name, (total, idle) in cur.items():
        old = prev.get(name)
        if old is None:
            usage[name] = 0.0
            continue
        dt = total - old[0]
        di = idle - old[1]
        usage[name] = max(0.0, min(100.0, 100.0 * (dt - di) / dt)) if dt > 0 else 0.0
    return usage


def memory_info():
    info = {}
    try:
        with open("/proc/meminfo", "r", encoding="utf-8") as f:
            for line in f:
                key, value = line.split(":", 1)
                info[key] = int(value.strip().split()[0]) * 1024
    except Exception:
        return {}

    total = info.get("MemTotal", 0)
    available = info.get("MemAvailable", 0)
    used = total - available if total else 0
    swap_total = info.get("SwapTotal", 0)
    swap_free = info.get("SwapFree", 0)
    return {
        "total": total,
        "used": used,
        "available": available,
        "free": info.get("MemFree", 0),
        "buffers": info.get("Buffers", 0),
        "cached": info.get("Cached", 0) + info.get("SReclaimable", 0),
        "swap_total": swap_total,
        "swap_used": max(0, swap_total - swap_free),
        "percent": round(used * 100.0 / total, 1) if total else 0.0,
    }


def temperature_info():
    temps = []
    for hwmon in glob.glob("/sys/class/hwmon/hwmon*"):
        chip = read_file(os.path.join(hwmon, "name"))
        for path in sorted(glob.glob(os.path.join(hwmon, "temp*_input"))):
            base = path[:-6]
            label = read_file(base + "_label") or os.path.basename(base)
            try:
                celsius = read_int(path) / 1000.0
            except Exception:
                continue
            if 0 < celsius < 150:
                temps.append(
                    {
                        "chip": chip,
                        "label": label,
                        "c": round(celsius, 1),
                    }
                )
    temps.sort(key=lambda x: x["c"], reverse=True)
    return temps


def disk_info():
    try:
        st = os.statvfs("/")
        total = st.f_frsize * st.f_blocks
        free = st.f_bavail * st.f_frsize
        used = total - free
        return {
            "total": total,
            "used": used,
            "free": free,
            "percent": round(used * 100.0 / total, 1) if total else 0.0,
        }
    except Exception:
        return {}


def wifi_signal(device):
    """Signal percent from /proc/net/wireless (no NetworkManager scan)."""
    for line in read_file("/proc/net/wireless").splitlines():
        if ":" not in line:
            continue
        name, rest = line.split(":", 1)
        if name.strip() != device:
            continue
        fields = rest.split()
        if len(fields) >= 2:
            try:
                quality = float(fields[1].rstrip("."))
            except Exception:
                break
            return max(0, min(100, round(quality * 100.0 / 70.0)))
    return 0


def network_info(previous=None):
    net = {"type": "none", "name": "Disconnected", "signal": 0, "ip": "", "gateway": ""}

    # Use the device state, not `nmcli dev wifi`: the scan list can temporarily
    # omit the AP we are associated with, which made the bar blink to
    # "Disconnected" while the link was fine.
    devices = run(["nmcli", "-t", "-f", "DEVICE,TYPE,STATE,CONNECTION", "device"])
    if not devices and previous and previous.get("type", "none") != "none":
        return previous

    for line in devices.splitlines():
        parts = line.split(":", 3)
        if len(parts) < 4:
            continue
        device, kind, state, connection = parts
        if kind == "wifi" and state == "connected":
            net = {
                "type": "wifi",
                "name": connection or device,
                "signal": wifi_signal(device),
                "ip": "",
                "gateway": "",
            }
            break
        if kind == "ethernet" and state.startswith("connected"):
            net = {
                "type": "ethernet",
                "name": connection or device,
                "signal": 100,
                "ip": "",
                "gateway": "",
            }
            break

    route = run(["ip", "route", "get", "1.1.1.1"]).split()
    if "src" in route:
        net["ip"] = route[route.index("src") + 1]
    else:
        for line in run(["ip", "-4", "-o", "addr", "show", "scope", "global"]).splitlines():
            parts = line.split()
            if "inet" in parts:
                net["ip"] = parts[parts.index("inet") + 1].split("/")[0]
                break

    for line in run(["ip", "route"]).splitlines():
        parts = line.split()
        if len(parts) >= 3 and parts[0] == "default":
            net["gateway"] = parts[2]
            break

    return net


def backlight_info():
    for dev in glob.glob("/sys/class/backlight/*"):
        current = read_int(os.path.join(dev, "brightness"))
        maximum = read_int(os.path.join(dev, "max_brightness"))
        if maximum > 0:
            return {"percent": round(current * 100.0 / maximum)}
    return None


def top_processes():
    out = run(["ps", "-eo", "pcpu=,pmem=,comm=", "--sort=-pcpu"])
    procs = []
    for line in out.splitlines()[:5]:
        parts = line.split(None, 2)
        if len(parts) >= 3:
            try:
                procs.append(
                    {
                        "cpu": round(float(parts[0]), 1),
                        "mem": round(float(parts[1]), 1),
                        "name": parts[2][:28],
                    }
                )
            except Exception:
                pass
    return procs


def main():
    prev = read_cpu_times()
    last_net = {"type": "none", "name": "Disconnected", "signal": 0, "ip": "", "gateway": ""}
    net_down_ticks = 0

    while True:
        time.sleep(1)
        cur = read_cpu_times()
        usage = cpu_usage(prev, cur)
        prev = cur

        try:
            load = [round(x, 2) for x in os.getloadavg()]
        except Exception:
            load = [0, 0, 0]

        cores = [
            {"id": name, "usage": round(value, 1)}
            for name, value in usage.items()
            if name != "cpu"
        ]
        cores.sort(key=lambda x: x["id"])

        net = network_info(last_net)
        if net["type"] == "none" and last_net["type"] != "none":
            net_down_ticks += 1
            if net_down_ticks < 4:
                net = last_net
        else:
            net_down_ticks = 0
            if net["type"] != "none":
                last_net = net

        data = {
            "cpu": {
                "usage": round(usage.get("cpu", 0.0), 1),
                "cores": cores,
                "load": load,
                "top": top_processes(),
            },
            "mem": memory_info(),
            "temps": temperature_info(),
            "disk": disk_info(),
            "net": net,
            "backlight": backlight_info(),
        }
        print(json.dumps(data), flush=True)


if __name__ == "__main__":
    main()
