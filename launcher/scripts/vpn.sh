#!/usr/bin/env bash
# VPN backend for the Quickshell launcher.
# All commands print JSON on stdout; human-readable errors go to stderr.
set -uo pipefail

VPN_CONF_DIR="${HOME}/.config/vpn"

notify() {
  local title="$1" body="${2:-}" urgency="${3:-normal}"
  if command -v notify-send >/dev/null 2>&1; then
    notify-send -a VPN -u "$urgency" -t 3000 "$title" "$body" >/dev/null 2>&1 || true
  fi
}

fail() {
  printf '%s\n' "$*" >&2
  exit 1
}

item() {
  # item <kind> <label> <subtitle> <glyph> <arg>
  jq -nc --arg kind "$1" --arg label "$2" --arg subtitle "$3" --arg glyph "$4" --arg arg "$5" \
    '{kind:$kind,label:$label,subtitle:$subtitle,glyph:$glyph,arg:$arg}'
}

get_active_nm_vpns() {
  nmcli -t -f NAME,TYPE connection show --active 2>/dev/null |
    awk -F: '($2 == "wireguard" || $2 == "vpn") && $1 != "nordlynx" { print $1 }'
}

get_nordvpn_active_summary() {
  command -v nordvpn >/dev/null 2>&1 || return 0
  local status_out status_line country city server
  status_out=$(nordvpn status 2>/dev/null || true)
  status_line=$(printf '%s\n' "$status_out" | awk -F': ' '/^Status:/ {print $2}' | tr -d '\r')
  [ -n "$status_line" ] && [ "$status_line" != "Disconnected" ] || return 0
  country=$(printf '%s\n' "$status_out" | awk -F': ' '/^Country:/ {print $2}' | tr -d '\r')
  city=$(printf '%s\n' "$status_out" | awk -F': ' '/^City:/ {print $2}' | tr -d '\r')
  server=$(printf '%s\n' "$status_out" | awk -F': ' '/^Hostname:/ {print $2}' | tr -d '\r')
  if [ -n "$country" ] && [ -n "$city" ]; then
    printf 'NordVPN (%s, %s)' "$city" "$country"
  elif [ -n "$server" ]; then
    printf 'NordVPN (%s)' "$server"
  else
    printf 'NordVPN (%s)' "$status_line"
  fi
}

get_active_summary() {
  local items=() line nord_summary
  while IFS= read -r line; do
    [ -n "$line" ] && items+=("$line")
  done < <(get_active_nm_vpns)

  nord_summary=$(get_nordvpn_active_summary)
  [ -n "$nord_summary" ] && items+=("$nord_summary")

  if [ "${#items[@]}" -eq 0 ]; then
    printf ''
  else
    printf '%s' "${items[0]}"
    local i
    for ((i = 1; i < ${#items[@]}; i++)); do
      printf ', %s' "${items[i]}"
    done
  fi
}

disconnect_all() {
  local silent="${1:-0}" disconnected=() conn nord_summary
  while IFS= read -r conn; do
    [ -z "$conn" ] && continue
    nmcli connection down id "$conn" >/dev/null 2>&1 && disconnected+=("$conn")
  done < <(get_active_nm_vpns)

  nord_summary=$(get_nordvpn_active_summary)
  if [ -n "$nord_summary" ] && nordvpn disconnect >/dev/null 2>&1; then
    disconnected+=("$nord_summary")
  fi

  if [ "$silent" != "1" ]; then
    if [ "${#disconnected[@]}" -gt 0 ]; then
      local joined="${disconnected[0]}" i
      for ((i = 1; i < ${#disconnected[@]}; i++)); do
        joined+=", ${disconnected[i]}"
      done
      notify "VPN Disconnected" "$joined"
    else
      notify "VPN" "No active VPN connection found" low
    fi
  fi
}

derive_wg_iface() {
  local name="$1" hash
  if [ "${#name}" -le 15 ] && [[ "$name" =~ ^[a-zA-Z0-9_-]+$ ]]; then
    printf '%s' "$name"
  else
    hash=$(printf '%s' "$name" | sha1sum | cut -c1-8)
    printf 'wg-%s' "$hash"
  fi
}

connect_wireguard() {
  local target="$1" conf_file="" conn_name=""
  if [ -f "$target" ]; then
    conf_file="$target"
    conn_name=$(basename "$target" .conf)
  elif [ -f "${VPN_CONF_DIR}/${target}.conf" ]; then
    conf_file="${VPN_CONF_DIR}/${target}.conf"
    conn_name="$target"
  else
    conn_name="$target"
  fi

  disconnect_all 1

  if ! nmcli -t -f NAME connection show 2>/dev/null | grep -Fxq "$conn_name"; then
    if [ -z "$conf_file" ] || [ ! -f "$conf_file" ]; then
      fail "Config file not found for ${conn_name}"
    fi
    local iface tmp_dir out
    iface=$(derive_wg_iface "$conn_name")
    tmp_dir=$(mktemp -d "${TMPDIR:-/tmp}/vpn-wg.XXXXXX") || fail "mktemp failed"
    ln -s "$conf_file" "${tmp_dir}/${iface}.conf"
    if ! out=$(nmcli connection import type wireguard file "${tmp_dir}/${iface}.conf" 2>&1); then
      rm -rf "$tmp_dir"
      fail "VPN import failed: $out"
    fi
    rm -rf "$tmp_dir"
    nmcli connection modify "$iface" connection.id "$conn_name" connection.autoconnect no >/dev/null 2>&1 || true
  fi

  local up_out
  if ! up_out=$(nmcli connection up id "$conn_name" 2>&1); then
    fail "VPN connection failed: $up_out"
  fi
  notify "VPN Connected" "WireGuard: ${conn_name}"
}

connect_nordvpn() {
  disconnect_all 1
  local label="${*:-Best Server}" out
  if ! out=$(nordvpn connect "$@" 2>&1); then
    fail "NordVPN failed: $out"
  fi
  local summary
  summary=$(get_nordvpn_active_summary)
  notify "VPN Connected" "${summary:-NordVPN ($label)}"
}

cmd_root() {
  local objs=() active conf name
  active=$(get_active_summary)
  if [ -n "$active" ]; then
    objs+=("$(item disconnect "󰅖  Disconnect (${active})" "Disconnect all VPNs" "󰅖" "")")
  else
    objs+=("$(item disconnect "󰅖  Disconnect All VPNs" "" "󰅖" "")")
  fi

  for conf in "$VPN_CONF_DIR"/*.conf; do
    [ -e "$conf" ] || continue
    name=$(basename "$conf" .conf)
    objs+=("$(item wireguard "󰖂  WireGuard: ${name}" "WireGuard profile" "󰖂" "$name")")
  done

  if command -v nordvpn >/dev/null 2>&1; then
    objs+=("$(item nord_quick "󰌾  NordVPN: Quick Connect" "Best server" "󰌾" "")")
    objs+=("$(item nord_countries "󰖟  NordVPN: Countries…" "Pick a country, then a city" "󰖟" "")")
    objs+=("$(item nord_groups "󰒓  NordVPN: Groups…" "P2P, Double VPN, Onion, …" "󰒓" "")")
  fi

  if [ "${#objs[@]}" -eq 0 ]; then
    echo '[]'
  else
    printf '%s\n' "${objs[@]}" | jq -s -c '.'
  fi
}

cmd_nord_countries() {
  local objs=() c label
  while IFS= read -r c; do
    [ -z "$c" ] && continue
    label="󰇧  ${c//_/ }"
    objs+=("$(item nord_country "$label" "$c" "󰇧" "$c")")
  done < <(nordvpn countries 2>/dev/null | tr -d '\r' | sort)
  if [ "${#objs[@]}" -eq 0 ]; then
    echo '[]'
  else
    printf '%s\n' "${objs[@]}" | jq -s -c '.'
  fi
}

cmd_nord_groups() {
  local objs=() g label
  while IFS= read -r g; do
    [ -z "$g" ] && continue
    label="󰒓  ${g//_/ }"
    objs+=("$(item nord_group "$label" "$g" "󰒓" "$g")")
  done < <(nordvpn groups 2>/dev/null | tr -d '\r' | sort)
  if [ "${#objs[@]}" -eq 0 ]; then
    echo '[]'
  else
    printf '%s\n' "${objs[@]}" | jq -s -c '.'
  fi
}

cmd_nord_cities() {
  local country="${1:?}" objs=() c label
  objs+=("$(item nord_city_any "󰌾  Any City in ${country//_/ }" "Let NordVPN choose" "󰌾" "")")
  while IFS= read -r c; do
    [ -z "$c" ] && continue
    label="󰅆  ${c//_/ }"
    objs+=("$(item nord_city "$label" "$c" "󰅆" "$c")")
  done < <(nordvpn cities "$country" 2>/dev/null | tr -d '\r' | sort)
  printf '%s\n' "${objs[@]}" | jq -s -c '.'
}

cmd_status() {
  local active
  active=$(get_active_summary)
  jq -nc --arg active "$active" '{connected:($active != ""), active:$active}'
}

case "${1:-root}" in
  root) cmd_root ;;
  nord-countries) cmd_nord_countries ;;
  nord-groups) cmd_nord_groups ;;
  nord-cities) shift; cmd_nord_cities "${1:?}" ;;
  connect-wg) shift; connect_wireguard "${1:?}" && echo '{"ok":true}' ;;
  disconnect) disconnect_all; echo '{"ok":true}' ;;
  nord-connect) shift; connect_nordvpn "$@" && echo '{"ok":true}' ;;
  status) cmd_status ;;
  *) fail "unknown command: ${1:-}" ;;
esac
