#!/bin/bash
# guard.sh - the GUARD DOG for sys_pet.
# Checks: watched.txt hash, listening ports, busy processes, zombies, auth logs.

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
source "$ROOT/config.sh"

WATCH_FILE="guard/watched.txt"
HASH_FILE="guard/watched.hash"
BASE_PORTS="guard/baseline_ports.txt"
AUTH_FALLBACK="guard/auth_test.log"
AUTH_STATE="guard/.auth_seen"
GUARD_JSON="web/guard.json"
ALERTS_LOG="web/alerts.log"
CPU_LIMIT=80
WEB_PORT=8080
ALLOWED="systemd|init|bash|sh|dash|python3|top|ps|awk|gawk|mawk|sleep|yes|curl|node|powershell.exe"
AUTH_PATTERNS="Failed password|authentication failure|Invalid user"

cd "$ROOT" && mkdir -p guard web
[ -f "$WATCH_FILE" ] || echo "Kip's secret treasure log" > "$WATCH_FILE"
touch "$AUTH_FALLBACK" "$AUTH_STATE"

ports() {
  ss -tuln | awk 'NR>1 {print $5}' | grep -v ":${WEB_PORT}$" | sort -u
}

auth_hits() {
  [ -r /var/log/auth.log ] && grep -E "$AUTH_PATTERNS" /var/log/auth.log 2>/dev/null
  grep -E "$AUTH_PATTERNS" "$AUTH_FALLBACK" 2>/dev/null
}

auth_count() {
  auth_hits | sed '/^$/d' | wc -l | tr -d ' '
}

busy_unknown() {
  top -bn2 -d1 -w256 2>/dev/null | awk -v lim="$CPU_LIMIT" '
    /^top -/ {r++}
    r==2 && $1 ~ /^[0-9]+$/ && $9+0 >= lim {print $12}
  ' | grep -Ev "^($ALLOWED)$" | head -n1 | tr -cd 'A-Za-z0-9._-'
}

zombie_procs() {
  ps -eo pid=,stat=,comm= 2>/dev/null | awk '$2 ~ /^Z/ && $3 !~ /^(ps|awk|gawk|mawk|wc|bash|sh|dash|grep|sort|head|tail|cat|sed|comm|ss|top)$/ {
    gsub(/[^A-Za-z0-9._-]/, "", $3);
    printf "%s:%s\n", $1, ($3=="" ? "zombie" : $3);
    exit
  }'
}


write_guard_json() {
  echo "{\"scared\": $1, \"reason\": \"$2\"}" > "$GUARD_JSON.tmp" && mv "$GUARD_JSON.tmp" "$GUARD_JSON"
}


save_baseline() {
  sha256sum "$WATCH_FILE" > "$HASH_FILE"
  ports > "$BASE_PORTS"
  auth_count > "$AUTH_STATE"
}

if [ "$1" = "reset" ]; then
  save_baseline
  write_guard_json "false" "All quiet around Kip."
  echo "Baseline saved."
  exit 0
fi

[ -f "$HASH_FILE" ] && [ -f "$BASE_PORTS" ] && [ -f "$AUTH_STATE" ] || save_baseline

last_reason=""
while true; do
  now=$(date '+%Y-%m-%d %H:%M:%S')
  scared="false"
  reason="All quiet around Kip."

  new_ports=$(comm -13 "$BASE_PORTS" <(ports))
  hog=$(busy_unknown)
  zombie=$(zombie_procs)

  count=$(auth_count)
  prev=$(cat "$AUTH_STATE" 2>/dev/null)
  [ "$prev" -eq "$prev" ] 2>/dev/null || prev=0
  failed_delta=""
  if [ "$count" -gt "$prev" ]; then
    echo "$count" > "$AUTH_STATE"
    failed_delta=$((count - prev))
  fi

  if ! sha256sum -c --status "$HASH_FILE" 2>/dev/null; then
    scared="true"
    reason="Something touched my treasure log!"
  elif [ -n "$new_ports" ]; then
    first_port=$(echo "$new_ports" | head -n1 | tr -cd 'A-Za-z0-9.:[]-')
    scared="true"
    reason="A new listening port appeared: $first_port"
  elif [ -n "$zombie" ]; then
    scared="true"
    reason="Zombie process detected: $zombie"
  elif [ -n "$failed_delta" ]; then
    scared="true"
    reason="Failed login attempts detected: +$failed_delta"
  elif [ -n "$hog" ]; then
    scared="true"
    reason="Unknown busy process: $hog"
  fi

  write_guard_json "$scared" "$reason"

  if [ "$scared" = "true" ] && [ "$reason" != "$last_reason" ]; then
    echo "$now | GUARD: $reason" >> "$ALERTS_LOG"
    command -v notify-send >/dev/null 2>&1 && notify-send "Kip Guard Alert" "$reason" 2>/dev/null
  fi

  [ "$scared" = "true" ] && last_reason="$reason" || last_reason=""
  sleep 3
done
