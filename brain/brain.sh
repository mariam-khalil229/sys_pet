#!/bin/bash
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
HISTORY="$ROOT/history/history.csv"
OUT="$ROOT/web/prediction.json"

SAMPLES=120        # use the last 120 readings (about 24 minutes)
TREND_FACTOR=2    # how many times we repeat the recent change (damped: 30 min would be 5x)
MAX_MOVE=20       # the forecast never moves more than 20 points from "now"

avg() { awk '{ s += $1 } END { if (NR > 0) printf "%.0f", s / NR }'; }   #byakhod line line yakhod mnhon bs awl row(cpu) w print el avg bta3hom

worst_day() {     # the weekday of the date that had the highest average CPU
  day=$(tail -n +2 "$HISTORY" | awk -F'[, ]' '{ s[$1] += $3; n[$1]++ } END { for (d in s) print s[d]/n[d], d }' | sort -nr | head -n 1 | cut -d' ' -f2)
  [ -n "$day" ] && date -d "$day" +%A || echo "Unknown"
} 

while true; do
  source "$ROOT/config.sh" #3ashan y2ra el CPU-TIRED mn el config.sh
  LIMIT=${CPU_WORRY:-$CPU_TIRED} #if condition en cpu_worry lw mawgoda yst3mlha lw la yst3ml el tired

  cpu_list=$(tail -n "$SAMPLES" "$HISTORY" | cut -d, -f2 | grep -E '^[0-9]+$')  #btakhod awl 60 rows mn history w bt cut el date w el time w bt5od el CPU column w bta5od el rows el feha numbers bs 
  count=$(echo "$cpu_list" | grep -c .)
  wd=$(worst_day)

  if [ "$count" -lt "$SAMPLES" ]; then #lw el count bta3 el rows el feha CPU numbers a2l mn 120 y3ny lesa ma3mlsh 120 reading fa hyktb el worried false 
    echo "{\"worried\":false,\"predicted_cpu\":-1,\"worst_day\":\"$wd\",\"reason\":\"still learning: $count of $SAMPLES readings\"}" > "$OUT"
  else
    old=$(echo "$cpu_list" | head -n $((SAMPLES / 2)) | avg)     # average of the older half
    new=$(echo "$cpu_list" | tail -n $((SAMPLES / 2)) | avg)     # average of the newer half
    move=$(( (new - old) * TREND_FACTOR )) #by7sb el change ely 7asl mn el old l el new w bydoublo 3ashan yst5dm el TREND_FACTOR
       
    [ "$move" -gt "$MAX_MOVE" ] && move=$MAX_MOVE #if the move is greater than the maximum move, set it to the maximum move
    [ "$move" -lt "-$MAX_MOVE" ] && move=-$MAX_MOVE
    pred=$(( new + move )) #b7sb el predicted cpu eno y add el move lel new cpu 
    [ "$pred" -gt 100 ] && pred=100
    [ "$pred" -lt 0 ] && pred=0
    [ "$pred" -ge "$LIMIT" ] && worried=true || worried=false
    echo "{\"worried\":$worried,\"predicted_cpu\":$pred,\"worst_day\":\"$wd\",\"reason\":\"CPU went from $old% to $new%, so I guess $pred% in 30 min\"}" > "$OUT"
  fi
  cat "$OUT"
  sleep 30
done