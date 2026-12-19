#!/bin/bash
# brain.sh - the BRAIN. Compares the OLD half and the NEW half of recent history to guess the future.
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
HISTORY="$ROOT/history/history.csv"
OUT="$ROOT/web/prediction.json"

SAMPLES=60        # use the last 60 readings (about 12 minutes)
TREND_FACTOR=2    # how many times we repeat the recent change (damped: 30 min would be 5x)
MAX_MOVE=20       # the forecast never moves more than 20 points from "now"

avg() { awk '{ s += $1 } END { if (NR > 0) printf "%.0f", s / NR }'; }   # average of the numbers it receives

worst_day() {     # the weekday of the date that had the highest average CPU
  day=$(tail -n +2 "$HISTORY" | awk -F'[, ]' '{ s[$1] += $3; n[$1]++ } END { for (d in s) print s[d]/n[d], d }' | sort -nr | head -n 1 | cut -d' ' -f2)
  [ -n "$day" ] && date -d "$day" +%A || echo "Unknown"
}

while true; do
  source "$ROOT/config.sh"
  LIMIT=${CPU_WORRY:-$CPU_TIRED}

  cpu_list=$(tail -n "$SAMPLES" "$HISTORY" | cut -d, -f2 | grep -E '^[0-9]+$')   # only the CPU column
  count=$(echo "$cpu_list" | grep -c .)
  wd=$(worst_day)

  if [ "$count" -lt "$SAMPLES" ]; then
    echo "{\"worried\":false,\"predicted_cpu\":-1,\"worst_day\":\"$wd\",\"reason\":\"still learning: $count of $SAMPLES readings\"}" > "$OUT"
  else
    old=$(echo "$cpu_list" | head -n $((SAMPLES / 2)) | avg)     # average of the older half
    new=$(echo "$cpu_list" | tail -n $((SAMPLES / 2)) | avg)     # average of the newer half
    move=$(( (new - old) * TREND_FACTOR ))                       # recent change, repeated
    [ "$move" -gt "$MAX_MOVE" ] && move=$MAX_MOVE
    [ "$move" -lt "-$MAX_MOVE" ] && move=-$MAX_MOVE
    pred=$(( new + move ))
    [ "$pred" -gt 100 ] && pred=100
    [ "$pred" -lt 0 ] && pred=0
    [ "$pred" -ge "$LIMIT" ] && worried=true || worried=false
    echo "{\"worried\":$worried,\"predicted_cpu\":$pred,\"worst_day\":\"$wd\",\"reason\":\"CPU went from $old% to $new%, so I guess $pred% in 30 min\"}" > "$OUT"
  fi
  cat "$OUT"
  sleep 30
done