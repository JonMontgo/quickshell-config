#!/usr/bin/env bash
# 1Password backend for the Quickshell launcher.
#
# This machine uses the 1Password desktop app integration, so we intentionally
# do NOT set OP_BIOMETRIC_UNLOCK_ENABLED=false. `op` talks to the running app
# and may trigger the system authentication prompt when the app is locked.
#
# All commands print JSON on stdout; errors go to stderr.
set -uo pipefail

notify() {
  local title="$1" body="${2:-}" urgency="${3:-normal}"
  if command -v notify-send >/dev/null 2>&1; then
    notify-send -a 1Password -u "$urgency" -t 3000 "$title" "$body" >/dev/null 2>&1 || true
  fi
}

fail() {
  printf '%s\n' "$*" >&2
  exit 1
}

run_op() {
  local err out rc
  local op_timeout="${OP_TIMEOUT:-60}"
  err=$(mktemp "${TMPDIR:-/tmp}/op-err.XXXXXX") || return 1
  out=$(timeout -k 5 "$op_timeout" "$@" 2>"$err")
  rc=$?
  if [ "$rc" -eq 124 ] || [ "$rc" -eq 137 ] || [ "$rc" -eq 143 ]; then
    printf '1Password did not respond in time. Unlock the 1Password app and retry.\n' >&2
    [ -s "$err" ] && cat "$err" >&2
    rm -f "$err"
    return 1
  fi
  if [ "$rc" -ne 0 ]; then
    cat "$err" >&2
    rm -f "$err"
    return "$rc"
  fi
  rm -f "$err"
  printf '%s' "$out"
}

# Shared field extractor. The same program is used for listing and copying so
# the indexes always line up.
field_jq() {
  cat <<'JQ'
def stringify_val:
  if . == null then ""
  elif type == "object" then
    (to_entries
      | map(select(.value != null and (.value | tostring) != ""))
      | map("\(.key): \(.value)")
      | join(", "))
  else
    tostring
  end;

[
  (.fields // [] | .[] |
    ((if (.type // "") == "OTP" then (.totp // .value) else .value end) | stringify_val) as $val |
    select(($val | length) > 0) |
    {
      label: (
        if (.section.label // "") != "" then
          "\(.section.label) › \((.label // "") | if . != "" then . else (.purpose // .id // "field") end)"
        else
          ((.label // "") | if . != "" then . else (.purpose // .id // "field") end)
        end
      ),
      type: (.type // "STRING"),
      purpose: (.purpose // ""),
      concealed: ((.type // "") == "CONCEALED" or (.purpose // "") == "PASSWORD"),
      is_otp: ((.type // "") == "OTP"),
      value: $val,
      priority: (
        if (.purpose // "") == "PASSWORD" or ((.label // "") | ascii_downcase) == "password" then 1
        elif (.type // "") == "OTP" then 2
        elif (.purpose // "") == "USERNAME" or ((.label // "") | ascii_downcase) == "username" then 3
        elif (.purpose // "") == "NOTES" then 5
        else 4
        end
      )
    }
  ),
  (.urls // [] | .[] |
    select((.href // "") | length > 0) |
    {
      label: ((.label // "") | if . != "" then . else "website" end),
      type: "URL",
      purpose: "URL",
      concealed: false,
      is_otp: false,
      value: .href,
      priority: 6
    }
  )
] | sort_by(.priority)
JQ
}

cmd_items() {
  local out
  out=$(run_op op item list --format json) || exit 1
  printf '%s' "$out" | jq -c '
    sort_by(.title | ascii_downcase)
    | map({
        id: .id,
        title: .title,
        category: (.category // ""),
        subtitle: (.additional_information // ""),
        vault: (.vault.name // "")
      })
  '
}

cmd_fields() {
  local id="${1:?}" out
  out=$(run_op op item get "$id" --format json) || exit 1
  printf '%s' "$out" | jq -c "$(field_jq) | to_entries | map({
    idx: .key,
    label: .value.label,
    type: .value.type,
    purpose: .value.purpose,
    concealed: .value.concealed,
    is_otp: .value.is_otp,
    preview: (
      if .value.concealed or .value.is_otp then
        \"••••••••\"
      else
        (.value.value | gsub(\"[\\\\r\\\\n\\\\t]+\"; \" \") | if length > 60 then .[0:57] + \"...\" else . end)
      end
    )
  })"
}

cmd_copy() {
  local id="${1:?}" idx="${2:?}" out value is_otp label
  out=$(run_op op item get "$id" --format json) || exit 1

  value=$(printf '%s' "$out" | jq -r --argjson i "$idx" "$(field_jq) | .[\$i].value")
  is_otp=$(printf '%s' "$out" | jq -r --argjson i "$idx" "$(field_jq) | .[\$i].is_otp")
  label=$(printf '%s' "$out" | jq -r --argjson i "$idx" "$(field_jq) | .[\$i].label")

  if [ "$is_otp" = "true" ] && [[ "$value" == otpauth://* ]]; then
    local otp
    otp=$(run_op op item get "$id" --otp 2>/dev/null || true)
    [ -n "$otp" ] && value="$otp"
  fi

  [ -n "$value" ] || fail "Field is empty"
  printf '%s' "$value" | wl-copy || fail "wl-copy failed"
  notify "1Password Copied" "$label"
  printf '{"ok":true,"label":%s}\n' "$(jq -Rn --arg l "$label" '$l')"
}

case "${1:-items}" in
  items) cmd_items ;;
  fields) shift; cmd_fields "${1:?}" ;;
  copy) shift; cmd_copy "${1:?}" "${2:?}" ;;
  *) fail "unknown command: ${1:-}" ;;
esac
