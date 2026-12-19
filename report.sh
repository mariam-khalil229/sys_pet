# report.sh - generates web/report.html from the last hour of history/history.csv

ROOT="$(cd "$(dirname "$0")" && pwd)"
source "$ROOT/config.sh"

HISTORY="$ROOT/history/history.csv"
OUT="$ROOT/web/report.html"
mkdir -p "$ROOT/web"

if [ ! -f "$HISTORY" ]; then
  echo "No history/history.csv found yet. Run the collector first."
  exit 1
fi

HOUR=$(date +%H)
BG_IMG="background/night.png"
if [ "$((10#$HOUR))" -ge 6 ] && [ "$((10#$HOUR))" -lt 18 ]; then
  BG_IMG="background/day.png"
fi



CUTOFF=$(date -d '1 hour ago' '+%F %T')       # ISO timestamps compare correctly as text
awk -F, -v c="$CUTOFF" 'NR>1 && $1 >= c' "$HISTORY" | awk -F, -v name="$PET_NAME" -v bg="$BG_IMG" ' 
BEGIN {
  n = 0; sc = 0; sm = 0; mc = 0;
}
$1 == "time" || $1 == "" { next }
{
  n++;
  t[n] = $1;
  c[n] = $2 + 0;
  m[n] = $3 + 0;
  d[n] = $4 + 0;
  nd[n] = (NF >= 7 && $7 != "" ? $7 + 0 : 0);
  nu[n] = (NF >= 8 && $8 != "" ? $8 + 0 : 0);
  sc += c[n];
  sm += m[n];
  if (c[n] > mc) mc = c[n];
}
END {
  print "<!DOCTYPE html>"
  print "<html lang=\"en\">"
  print "<head>"
  print "<meta charset=\"utf-8\">"
  print "<title>" name " - 1-Hour Report</title>"
  print "<style>"
  print "body {"
  print "  font-family: Arial, sans-serif;"
  print "  background-color: #0e2433;"
  print "  background-image: url(\"" bg "\");"
  print "  background-size: cover;"
  print "  background-position: center;"
  print "  background-repeat: no-repeat;"
  print "  background-attachment: fixed;"
  print "  color: #ffffff;"
  print "  margin: 0;"
  print "  padding: 24px;"
  print "  min-height: 100vh;"
  print "}"
  print ".wrap { max-width: 860px; margin: 0 auto; }"
  print "h1 { margin-top: 0; text-shadow: 0 2px 8px rgba(0, 0, 0, 0.55); }"
  print ".summary {"
  print "  background: rgba(23, 58, 99, 0.92);"
  print "  border: 1px solid rgba(110, 185, 255, 0.55);"
  print "  padding: 14px 18px;"
  print "  border-radius: 10px;"
  print "  margin-bottom: 20px;"
  print "  box-shadow: 0 6px 18px rgba(0, 0, 0, 0.35);"
  print "}"
  print ".summary p { margin: 0; }"
  print "table {"
  print "  width: 100%;"
  print "  background: rgba(14, 36, 58, 0.92);"
  print "  border: 1px solid rgba(110, 185, 255, 0.45);"
  print "  color: #eef6ff;"
  print "  border-collapse: collapse;"
  print "  border-radius: 10px;"
  print "  overflow: hidden;"
  print "  box-shadow: 0 6px 18px rgba(0, 0, 0, 0.35);"
  print "}"
  print "th, td { padding: 8px 12px; border-bottom: 1px solid rgba(110, 185, 255, 0.2); text-align: left; font-size: 14px; }"
  print "th { background: rgba(25, 66, 112, 0.95); color: #ffffff; }"
  print "tr:last-child td { border-bottom: none; }"
  print ".cpu-cell { display: flex; align-items: center; gap: 8px; }"
  print ".bar-track { width: 180px; height: 18px; background: rgba(255, 255, 255, 0.12); border-radius: 6px; overflow: hidden; flex-shrink: 0; }"
  print ".bar { background: #14b88a; height: 100%; border-radius: 6px; transition: width 0.2s ease; }"
  print ".cpu-num { min-width: 34px; font-variant-numeric: tabular-nums; white-space: nowrap; }"
  print ".net-cell { white-space: nowrap; font-variant-numeric: tabular-nums; }"
  print "a { color: #9be7ff; display: inline-block; margin-bottom: 16px; font-weight: bold; text-shadow: 0 1px 6px rgba(0, 0, 0, 0.6); }"
  print "</style>"
  print "</head>"
  print "<body>"
  print "<div class=\"wrap\">"
  print "<a href=\"index.html\">← Back to " name "</a>"
  print "<h1>" name " — Last Hour Report</h1>"

  if (n == 0) {
    print "<div class=\"summary\"><p>No measurements recorded yet.</p></div>"
  } else {
    step = int(n / 25) + 1
    printf "<div class=\"summary\"><p><strong>%d</strong> measurements · Avg CPU: <strong>%.0f%%</strong> · Peak CPU: <strong>%d%%</strong> · Avg Mem: <strong>%.0f%%</strong></p></div>\n", n, sc / n, mc, sm / n
    print "<table>"
    print "<tr><th>Time</th><th>CPU</th><th>Mem</th><th>Disk</th><th>Network</th></tr>"
    for (i = n; i >= 1; i -= step) {
      w = c[i]
      if (w < 0) w = 0
      if (w > 100) w = 100
      printf "<tr><td>%s</td><td><div class=\"cpu-cell\"><div class=\"bar-track\"><div class=\"bar\" style=\"width:%d%%\"></div></div><span class=\"cpu-num\">%d%%</span></div></td><td>%d%%</td><td>%d%%</td><td class=\"net-cell\">↓ %d / ↑ %d KB/s</td></tr>\n", t[i], w, c[i], m[i], d[i], nd[i], nu[i]
    }
    print "</table>"
  }

  print "</div>"
  print "</body>"
  print "</html>"
}
' > "$OUT"

echo "Generated $OUT"
