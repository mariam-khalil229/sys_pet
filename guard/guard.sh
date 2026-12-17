cat <<'EOF' > guard/guard.sh
#!/bin/bash

WATCH_FILE="guard/watched.txt"
HASH_FILE="guard/watched.hash"
BASE_PORTS="guard/baseline_ports.txt"
GUARD_JSON="web/guard.json"
ALERTS_LOG="web/alerts.log"
CPU_LIMIT=80

mkdir -p guard web

if [ ! -f "$WATCH_FILE" ]; then
  echo "Kip's secret treasure log" > "$WATCH_FILE"
fi

if [ "$1" = "reset" ]; then
  sha256sum "$WATCH_FILE" > "$HASH_FILE"
  ss -tuln | awk 'NR>1 {print $5}' | sort -u > "$BASE_PORTS"
  echo '{"scared": false, "reason": "All quiet around Kip."}' > "$GUARD_JSON"
  echo "Baseline saved."
  exit 0
fi

if [ ! -f "$HASH_FILE" ] || [ ! -f "$BASE_PORTS" ]; then
  sha256sum "$WATCH_FILE" > "$HASH_FILE"
  ss -tuln | awk 'NR>1 {print $5}' | sort -u > "$BASE_PORTS"
fi

was_scared="false"

while true; do
  now=$(date '+%Y-%m-%d %H:%M:%S')
  ss -tuln | awk 'NR>1 {print $5}' | sort -u > guard/current_ports.txt
  new_ports=$(comm -13 "$BASE_PORTS" guard/current_ports.txt)
  rm -f guard/current_ports.txt

  hog=$(ps -eo comm,%cpu --no-headers | awk -v limit="$CPU_LIMIT" '$2+0 >= limit {print $1; exit}')

  scared="false"
  reason="All quiet around Kip."

  if ! sha256sum -c --status "$HASH_FILE"; then
    scared="true"
    reason="Something touched my treasure log!"
  elif [ -n "$new_ports" ]; then
    scared="true"
    reason="A new listening port appeared!"
  elif [ -n "$hog" ]; then
    scared="true"
    reason="A noisy process is using too much CPU: $hog"
  fi

  echo "{\"scared\": $scared, \"reason\": \"$reason\"}" > "$GUARD_JSON"

  if [ "$scared" = "true" ] && [ "$was_scared" = "false" ]; then
    echo "[$now] GUARD: $reason" >> "$ALERTS_LOG"
    if command -v notify-send >/dev/null 2>&1; then
      notify-send "Kip Guard Alert" "$reason" 2>/dev/null || true
    fi
  fi

  was_scared="$scared"
  sleep 4
done
EOF
