#!/bin/bash
# brain.sh - the BRAIN. Learns "normal" from history.csv and predicts CPU 30 minutes ahead.
# It reads the real timestamps, so it still works if the collector is slower than INTERVAL.
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
source "$ROOT/config.sh"                 # CPU_TIRED = the level where the pet becomes worried
HISTORY="$ROOT/history/history.csv"
OUT="$ROOT/web/prediction.json"

WINDOW_SEC=600     # learn from the last 10 minutes
NOW_SEC=120        # "now" = average of the last 2 minutes (CPU is jumpy, one reading is not enough)
DAMP=0.5           # trust only half of the straight-line trend over 30 min
MAX_TREND=20       # the trend can move the forecast by at most 20 points
HORIZON=1800       # 30 minutes in seconds

write_json() { echo "$1" > "$OUT.tmp" && mv "$OUT.tmp" "$OUT"; }

worst_day() {      # weekday with the highest average CPU; `date` runs once per unique day
  awk -F, 'NR>1 && $2 ~ /^[0-9]+$/ {
    split($1, d, " "); date = d[1]
    if (!(date in name)) { cmd = "date -d \"" date "\" +%A 2>/dev/null"; cmd | getline name[date]; close(cmd) }
    if (name[date] != "") { sum[name[date]] += $2; cnt[name[date]]++ }
  }
  END { best = "Unknown"; max = -1
        for (k in sum) if (sum[k]/cnt[k] > max) { max = sum[k]/cnt[k]; best = k }
        print best }' "$HISTORY"
}

while true; do
  if [ ! -f "$HISTORY" ]; then
    write_json '{"worried":false,"predicted_cpu":-1,"worst_day":"Unknown","reason":"still learning: no history yet"}'
    sleep 30; continue
  fi
  wd=$(worst_day)

  json=$(awk -F, 'NR>1 && $2 ~ /^[0-9]+$/ { split($1,a," "); split(a[2],t,":"); print t[1]*3600+t[2]*60+t[3], $2 }' "$HISTORY" \
    | tail -n 400 | awk -v win="$WINDOW_SEC" -v nowsec="$NOW_SEC" -v damp="$DAMP" -v mx="$MAX_TREND" \
        -v hz="$HORIZON" -v lim="${CPU_WORRY:-$CPU_TIRED}" -v wd="$wd" '
    { n++; s = $1; if (n > 1) { d = s - prev; if (d < 0) d += 86400; el += d }   # +86400 handles midnight
      x[n] = el; y[n] = $2; prev = s }
    END {
      if (n < 2) { printf "{\"worried\":false,\"predicted_cpu\":-1,\"worst_day\":\"%s\",\"reason\":\"still learning: %d samples\"}\n", wd, n; exit }
      first = 1; while (x[n] - x[first] > win) first++            # keep only the last WINDOW_SEC
      span = x[n] - x[first]; m = n - first + 1
      if (span < 0.8 * win) {
        printf "{\"worried\":false,\"predicted_cpu\":-1,\"worst_day\":\"%s\",\"reason\":\"still learning: %.0f of %d minutes of history\"}\n", wd, span/60, win/60; exit }
      for (i = first; i <= n; i++) { sx += x[i]; sy += y[i]; sxx += x[i]*x[i]; sxy += x[i]*y[i] }
      slope = (m*sxy - sx*sy) / (m*sxx - sx*sx)                    # least squares, % per second
      for (i = n; i >= first && x[n] - x[i] <= nowsec; i--) { now += y[i]; k++ }
      now /= k
      move = slope * damp * hz
      if (move > mx) move = mx; if (move < -mx) move = -mx
      pred = now + move
      if (pred < 0) pred = 0; if (pred > 100) pred = 100
      printf "{\"worried\":%s,\"predicted_cpu\":%.0f,\"worst_day\":\"%s\",", (pred >= lim ? "true" : "false"), pred, wd
      printf "\"reason\":\"CPU now %.0f%%, trend %+.1f%% per 10 min, 30-min forecast %.0f%%\"}\n", now, slope*600, pred
    }')
  write_json "$json"
  cat "$OUT"
  sleep 30
done