
#!/bin/bash

CSV_FILE="history/history.csv"
PRED_JSON="web/prediction.json"
WORRIED_CPU=75

mkdir -p web

if [ ! -f "$CSV_FILE" ]; then
  echo '{"worried": false, "predicted_cpu": 0, "worst_day": "Unknown", "reason": "Still learning: no history yet."}' > "$PRED_JSON"
  exit 0
fi

worst_day=$(awk -F, 'NR>1 {
  split($1, d, " ");
  cmd = "date -d \"" d[1] "\" +%A";
  cmd | getline day;
  close(cmd);
  if (day != "") {
    sum[day] += $2;
    cnt[day]++;
  }
}
END {
  max_avg = -1;
  best = "Unknown";
  for (k in sum) {
    avg = sum[k] / cnt[k];
    if (avg > max_avg) {
      max_avg = avg;
      best = k;
    }
  }
  print best;
}' "$CSV_FILE")

rows=$(awk -F, 'NR>1 {print $2}' "$CSV_FILE" | tail -n 120)
count=$(echo "$rows" | grep -c '[0-9]')

if [ "$count" -lt 120 ]; then
  echo "{\"worried\": false, \"predicted_cpu\": 0, \"worst_day\": \"$worst_day\", \"reason\": \"Still learning: $count of 120 samples.\"}" > "$PRED_JSON"
  exit 0
fi

first_avg=$(echo "$rows" | head -n 60 | awk '{sum+=$1} END {printf "%.1f", sum/NR}')
second_avg=$(echo "$rows" | tail -n 60 | awk '{sum+=$1} END {printf "%.1f", sum/NR}')

pred=$(awk -v a="$first_avg" -v b="$second_avg" -v lim="$WORRIED_CPU" -v wd="$worst_day" '
BEGIN {
  diff = b - a;
  proj = b + (diff * 6);
  if (proj < 0) proj = 0;
  if (proj > 100) proj = 100;
  worried = (proj >= lim) ? "true" : "false";
  printf "{\"worried\": %s, \"predicted_cpu\": %.1f, \"worst_day\": \"%s\", \"reason\": \"Avg CPU moved from %.1f%% to %.1f%%; 30-min guess is %.1f%%.\"}\n", worried, proj, wd, a, b, proj;
}')

echo "$pred" > "$PRED_JSON"

