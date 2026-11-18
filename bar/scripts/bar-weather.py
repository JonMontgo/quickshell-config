#!/usr/bin/env python3
"""Long-running weather feed for the Quickshell bar.

Location:
  * optional manual override in ~/.config/quickshell/bar/weather.conf
  * otherwise geolocated from the public IP via ipinfo.io
  * while a VPN is active the last non-VPN location is reused from
    ~/.cache/quickshell/weather-location.json

Weather data comes from Open-Meteo (no API key required).
Prints one JSON object per refresh (every 10 minutes, or once a minute while
offline).
"""

import json
import os
import shutil
import subprocess
import time
import urllib.parse
import urllib.request
from datetime import datetime

HOME = os.path.expanduser("~")
CONF_PATH = os.path.join(HOME, ".config/quickshell/bar/weather.conf")
CACHE_PATH = os.path.join(HOME, ".cache/quickshell/weather-location.json")

WEATHER_INTERVAL = 600  # seconds between Open-Meteo refreshes
RETRY_INTERVAL = 60  # when weather or location lookup failed
LOCATION_TTL = 3 * 3600  # re-geolocate the IP this often

COMPASS = ["N", "NE", "E", "SE", "S", "SW", "W", "NW"]

# WMO weather codes -> short description.
WMO_TEXT = {
    0: "Clear",
    1: "Mainly clear",
    2: "Partly cloudy",
    3: "Overcast",
    45: "Fog",
    48: "Rime fog",
    51: "Light drizzle",
    53: "Drizzle",
    55: "Heavy drizzle",
    56: "Freezing drizzle",
    57: "Freezing drizzle",
    61: "Light rain",
    63: "Rain",
    65: "Heavy rain",
    66: "Freezing rain",
    67: "Freezing rain",
    71: "Light snow",
    73: "Snow",
    75: "Heavy snow",
    77: "Snow grains",
    80: "Light showers",
    81: "Showers",
    82: "Heavy showers",
    85: "Light snow showers",
    86: "Snow showers",
    95: "Thunderstorm",
    96: "Thunderstorm, hail",
    99: "Thunderstorm, hail",
}

# Weather Icons glyphs from the Nerd Font.
ICON_SUNNY = "\ue30d"
ICON_CLEAR_NIGHT = "\ue32b"
ICON_PARTLY_DAY = "\ue302"
ICON_PARTLY_NIGHT = "\ue32e"
ICON_CLOUDY = "\ue312"
ICON_FOG = "\ue313"
ICON_DRIZZLE_DAY = "\ue30b"
ICON_DRIZZLE_NIGHT = "\ue336"
ICON_RAIN_DAY = "\ue308"
ICON_RAIN_NIGHT = "\ue333"
ICON_SNOW_DAY = "\ue30a"
ICON_SNOW_NIGHT = "\ue335"
ICON_SHOWERS_DAY = "\ue309"
ICON_SHOWERS_NIGHT = "\ue334"
ICON_SNOW_WIND = "\ue35e"
ICON_STORM_DAY = "\ue30f"
ICON_STORM_NIGHT = "\ue338"
ICON_LIGHTNING_DAY = "\ue305"
ICON_LIGHTNING_NIGHT = "\ue330"
ICON_NA = "\ue374"


def read_file(path, default=""):
    try:
        with open(path, "r", encoding="utf-8", errors="replace") as f:
            return f.read().strip()
    except Exception:
        return default


def file_mtime(path):
    try:
        return os.path.getmtime(path)
    except Exception:
        return 0


def http_json(url, timeout=10):
    request = urllib.request.Request(url, headers={"User-Agent": "quickshell-bar/1.0"})
    with urllib.request.urlopen(request, timeout=timeout) as response:
        return json.loads(response.read().decode("utf-8"))


# ------------------------------------------------------------------ config


def read_conf():
    conf = {"latitude": None, "longitude": None, "location": "", "units": "fahrenheit"}
    for line in read_file(CONF_PATH).splitlines():
        line = line.split("#", 1)[0].strip()
        if not line or "=" not in line:
            continue
        key, value = (part.strip() for part in line.split("=", 1))
        if key in ("latitude", "longitude"):
            try:
                conf[key] = float(value)
            except ValueError:
                pass
        elif key == "location":
            conf["location"] = value
        elif key == "units" and value.lower() in ("fahrenheit", "celsius"):
            conf["units"] = value.lower()
    return conf


# -------------------------------------------------------------- geolocation


def is_vpn_active():
    """True when a full-tunnel VPN is up.

    Covers NetworkManager VPN/WireGuard connections and NordVPN. Tailscale is
    only counted when it is actually routing through an exit node.
    """
    try:
        out = subprocess.check_output(
            ["nmcli", "-t", "-f", "NAME,TYPE", "connection", "show", "--active"],
            stderr=subprocess.DEVNULL,
            timeout=3,
            text=True,
        )
        for line in out.splitlines():
            if line.rsplit(":", 1)[-1] in ("vpn", "wireguard"):
                return True
    except Exception:
        pass

    if shutil.which("nordvpn"):
        try:
            out = subprocess.check_output(
                ["nordvpn", "status"],
                stderr=subprocess.DEVNULL,
                timeout=3,
                text=True,
            )
            if "Status: Connected" in out:
                return True
        except Exception:
            pass

    if shutil.which("tailscale"):
        try:
            out = subprocess.check_output(
                ["tailscale", "status", "--json"],
                stderr=subprocess.DEVNULL,
                timeout=3,
                text=True,
            )
            if json.loads(out).get("ExitNodeStatus"):
                return True
        except Exception:
            pass

    return False


def load_cache():
    try:
        with open(CACHE_PATH, "r", encoding="utf-8") as f:
            cached = json.load(f)
        if "lat" in cached and "lon" in cached:
            return cached
    except Exception:
        pass
    return None


def save_cache(entry):
    try:
        os.makedirs(os.path.dirname(CACHE_PATH), exist_ok=True)
        tmp = CACHE_PATH + ".tmp"
        with open(tmp, "w", encoding="utf-8") as f:
            json.dump(entry, f)
        os.replace(tmp, CACHE_PATH)
    except Exception:
        pass


def resolve_location(conf):
    if conf["latitude"] is not None and conf["longitude"] is not None:
        return {
            "lat": conf["latitude"],
            "lon": conf["longitude"],
            "label": conf["location"] or "Manual location",
            "source": "manual",
        }

    cached = load_cache()
    if cached and time.time() - cached.get("ts", 0) < LOCATION_TTL:
        return cached

    # A VPN's exit IP would make the weather jump to the server's city, so keep
    # the last location seen without one.
    vpn = is_vpn_active()
    if vpn and cached:
        return cached

    try:
        info = http_json("https://ipinfo.io/json")
        lat, lon = (float(part) for part in info["loc"].split(","))
        label = ", ".join(
            part for part in (info.get("city"), info.get("region")) if part
        )
        entry = {
            "lat": lat,
            "lon": lon,
            "label": label or info.get("country", ""),
            "ts": time.time(),
            "source": "ip",
        }
        # Only remember locations that were not resolved through a VPN.
        if not vpn:
            save_cache(entry)
        return entry
    except Exception:
        return cached


# ------------------------------------------------------------------ weather


def weather_icon(code, is_day):
    day = bool(is_day)
    if code in (0, 1):
        return ICON_SUNNY if day else ICON_CLEAR_NIGHT
    if code == 2:
        return ICON_PARTLY_DAY if day else ICON_PARTLY_NIGHT
    if code == 3:
        return ICON_CLOUDY
    if code in (45, 48):
        return ICON_FOG
    if code in (51, 53, 55, 56, 57):
        return ICON_DRIZZLE_DAY if day else ICON_DRIZZLE_NIGHT
    if code in (61, 63, 65, 66, 67):
        return ICON_RAIN_DAY if day else ICON_RAIN_NIGHT
    if code in (71, 73, 75, 77):
        return ICON_SNOW_DAY if day else ICON_SNOW_NIGHT
    if code in (80, 81, 82):
        return ICON_SHOWERS_DAY if day else ICON_SHOWERS_NIGHT
    if code in (85, 86):
        return ICON_SNOW_WIND
    if code == 95:
        return ICON_STORM_DAY if day else ICON_STORM_NIGHT
    if code in (96, 99):
        return ICON_LIGHTNING_DAY if day else ICON_LIGHTNING_NIGHT
    return ICON_NA


def weather_text(code):
    return WMO_TEXT.get(code, "Unknown")


def compass(degrees):
    try:
        return COMPASS[int((float(degrees) % 360) / 45 + 0.5) % 8]
    except Exception:
        return ""


def round_or_zero(value):
    try:
        return round(float(value))
    except Exception:
        return 0


def pick(values, index, default=0):
    try:
        return values[index]
    except Exception:
        return default


def fmt_clock(iso):
    try:
        return datetime.fromisoformat(iso).strftime("%-I:%M %p")
    except Exception:
        return ""


def fetch_weather(loc, units):
    metric = units == "celsius"
    params = {
        "latitude": f"{loc['lat']:.4f}",
        "longitude": f"{loc['lon']:.4f}",
        "current": (
            "temperature_2m,relative_humidity_2m,apparent_temperature,is_day,"
            "precipitation,weather_code,wind_speed_10m,wind_direction_10m,"
            "wind_gusts_10m"
        ),
        "hourly": "temperature_2m,weather_code,precipitation_probability",
        "daily": (
            "weather_code,temperature_2m_max,temperature_2m_min,"
            "precipitation_probability_max,sunrise,sunset"
        ),
        "timezone": "auto",
        "forecast_days": "5",
        "temperature_unit": "celsius" if metric else "fahrenheit",
        "wind_speed_unit": "kmh" if metric else "mph",
        "precipitation_unit": "mm" if metric else "inch",
    }
    url = "https://api.open-meteo.com/v1/forecast?" + urllib.parse.urlencode(params)
    data = http_json(url)

    current = data.get("current") or {}
    code = current.get("weather_code", 0)
    is_day = current.get("is_day", 1)

    daily = data.get("daily") or {}
    sunrise = (daily.get("sunrise") or [""])[0]
    sunset = (daily.get("sunset") or [""])[0]

    # Day/night for each hourly entry, so the icons are right after sunset.
    day_bounds = {}
    for index, day in enumerate(daily.get("time") or []):
        day_bounds[day] = (
            (daily.get("sunrise") or [""])[index],
            (daily.get("sunset") or [""])[index],
        )

    hourly_data = data.get("hourly") or {}
    times = hourly_data.get("time") or []
    current_hour = str(current.get("time", ""))[:13] + ":00"
    start = 0
    for index, stamp in enumerate(times):
        if stamp >= current_hour:
            start = index
            break

    hourly = []
    for index in range(start, min(start + 6, len(times))):
        stamp = times[index]
        bounds = day_bounds.get(stamp[:10])
        hour_is_day = is_day
        if bounds and bounds[0] and bounds[1]:
            hour_is_day = 1 if bounds[0][11:] <= stamp[11:] <= bounds[1][11:] else 0
        hour_code = (hourly_data.get("weather_code") or [0])[index]
        rain = (hourly_data.get("precipitation_probability") or [None])[index]
        hourly.append(
            {
                "time": datetime.fromisoformat(stamp).strftime("%-I %p"),
                "icon": weather_icon(hour_code, hour_is_day),
                "temp": round_or_zero(
                    (hourly_data.get("temperature_2m") or [0])[index]
                ),
                "rain": round_or_zero(rain) if rain is not None else 0,
            }
        )

    forecast = []
    for index, date in enumerate(daily.get("time") or []):
        day_code = pick(daily.get("weather_code"), index)
        forecast.append(
            {
                "day": "Today"
                if index == 0
                else datetime.fromisoformat(date).strftime("%a"),
                "icon": weather_icon(day_code, 1),
                "high": round_or_zero(pick(daily.get("temperature_2m_max"), index)),
                "low": round_or_zero(pick(daily.get("temperature_2m_min"), index)),
                "rain": round_or_zero(
                    pick(daily.get("precipitation_probability_max"), index)
                ),
            }
        )

    return {
        "ok": True,
        "units": "celsius" if metric else "fahrenheit",
        "wind_unit": "km/h" if metric else "mph",
        "location": loc.get("label", ""),
        "updated": datetime.now().strftime("%-I:%M %p"),
        "current": {
            "temp": round_or_zero(current.get("temperature_2m")),
            "feels": round_or_zero(current.get("apparent_temperature")),
            "humidity": round_or_zero(current.get("relative_humidity_2m")),
            "wind": round_or_zero(current.get("wind_speed_10m")),
            "gusts": round_or_zero(current.get("wind_gusts_10m")),
            "wind_compass": compass(current.get("wind_direction_10m")),
            "precip": current.get("precipitation", 0) or 0,
            "code": code,
            "is_day": is_day,
            "icon": weather_icon(code, is_day),
            "text": weather_text(code),
        },
        "today": {
            "high": round_or_zero((daily.get("temperature_2m_max") or [0])[0]),
            "low": round_or_zero((daily.get("temperature_2m_min") or [0])[0]),
            "rain": round_or_zero(
                (daily.get("precipitation_probability_max") or [0])[0]
            ),
            "sunrise": fmt_clock(sunrise),
            "sunset": fmt_clock(sunset),
        },
        "hourly": hourly,
        "daily": forecast,
    }


# --------------------------------------------------------------------- main


def sleep_until_config_change(seconds):
    """Sleep, but wake early so edits to weather.conf apply quickly."""
    mtime = file_mtime(CONF_PATH)
    deadline = time.time() + seconds
    while time.time() < deadline:
        time.sleep(5)
        if file_mtime(CONF_PATH) != mtime:
            return
        if time.time() >= deadline:
            return


def main():
    last_good = None
    while True:
        conf = read_conf()
        loc = resolve_location(conf)

        if loc:
            try:
                payload = fetch_weather(loc, conf["units"])
                last_good = payload
            except Exception:
                payload = dict(last_good, stale=True) if last_good else {
                    "ok": False,
                    "error": "Weather unavailable",
                }
        else:
            payload = dict(last_good, stale=True) if last_good else {
                "ok": False,
                "error": "No location available",
            }

        print(json.dumps(payload), flush=True)
        sleep_until_config_change(
            WEATHER_INTERVAL if payload.get("ok") else RETRY_INTERVAL
        )


if __name__ == "__main__":
    main()
