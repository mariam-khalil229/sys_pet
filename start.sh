#!/usr/bin/env bash
# start.sh - starts the web server, collector, brain, guard dog, and inline report refresh

cd "$(dirname "$0")"
bash stop.sh >/dev/null 2>&1
mkdir -p logs web
: > .pids

# Load .env if present (for InfluxDB credentials used by report.sh / collector.sh)
if [ -f ".env" ]; then
  set -a
  source .env
  set +a
fi

python3 -m http.server 8080 --directory web > logs/web.out 2>&1 &
echo $! >> .pids
sleep 1

bash collector/collect.sh > logs/collector.out 2>&1 &
echo $! >> .pids

if [ -f "brain/brain.sh" ]; then
  bash brain/brain.sh > logs/brain.out 2>&1 &
  echo $! >> .pids
fi

if [ -f "guard/guard.sh" ]; then
  bash guard/guard.sh > logs/guard.out 2>&1 &
  echo $! >> .pids
fi

# Refresh report data in the background for the inline view on http://localhost:8080
if [ -f "report.sh" ]; then
  bash report.sh > logs/report.out 2>&1 || true
  (
    while true; do
      sleep 60
      bash report.sh >> logs/report.out 2>&1 || true
    done
  ) &
  echo $! >> .pids
fi

echo "SysPet is running! Open http://localhost:8080 in your browser."
echo "To stop it, run: bash stop.sh"
