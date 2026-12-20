#!/bin/bash

DURATION=30
LOAD_DURATION=60

# find the project folder
# works from the project root or from a sub folder
ROOT=$(cd "$(dirname "$0")" && pwd)
if [ ! -d "$ROOT/guard" ]; then
  ROOT=$(cd "$ROOT/.." && pwd)
fi
WATCH_FILE="$ROOT/guard/watched.txt"
AUTH_LOG="$ROOT/guard/auth_test.log"
HISTORY_FILE="$ROOT/history/history.csv"
PREDICTION_FILE="$ROOT/web/prediction.json"
TMP_DISK="$ROOT/.sys_pet_disk_test.bin"

reset_guard() {
  if [ -f "$ROOT/guard/guard.sh" ]; then
    bash "$ROOT/guard/guard.sh" reset &>/dev/null
  fi
}

# always clean up temp files, background jobs, and guard state on exit or Ctrl+C
cleanup() {
  kill $(jobs -p) 2>/dev/null || true
  wait 2>/dev/null || true
  rm -f "$TMP_DISK" "$WATCH_FILE.backup" "$AUTH_LOG.tmp"
  reset_guard
}
trap cleanup EXIT INT TERM

# 1) CPU + Load
cpu_load_test() {
  echo ">>> CPU & Load (12 workers) for ${LOAD_DURATION}s..."
  for i in {1..12}; do
    yes > /dev/null &
  done
  sleep "$LOAD_DURATION"
  kill $(jobs -p) 2>/dev/null || true
  wait 2>/dev/null || true
  echo ">>> Done."
}

# 2) Download
download_test() {
  echo ">>> Download for ${DURATION}s..."
  end=$((SECONDS + DURATION))
  while [ $SECONDS -lt $end ]; do
    curl --silent --output /dev/null --max-time "$DURATION" \
      "https://speed.cloudflare.com/__down?bytes=25000000"
  done
  echo ">>> Done."
}

# 3) Upload
upload_test() {
  echo ">>> Upload for ${DURATION}s..."
  end=$((SECONDS + DURATION))
  while [ $SECONDS -lt $end ]; do
    dd if=/dev/zero bs=1M count=10 2>/dev/null | \
      curl --silent --output /dev/null --max-time "$DURATION" \
        -X POST --data-binary @- "https://speed.cloudflare.com/__up"
  done
  echo ">>> Done."
}

# 4) RAM
ram_test() {
  echo ">>> RAM 512 MB for ${DURATION}s..."
  data=$(head -c $((512 * 1024 * 1024)) /dev/zero | tr '\0' 'x')
  sleep "$DURATION"
  data=""
  echo ">>> Done."
}

# 5) Guard: treasure log touched
watched_file_test() {
  echo ">>> Changing watched.txt for ${DURATION}s..."
  cp "$WATCH_FILE" "$WATCH_FILE.backup"
  echo "someone was here" >> "$WATCH_FILE"
  sleep "$DURATION"
  cp "$WATCH_FILE.backup" "$WATCH_FILE"
  rm -f "$WATCH_FILE.backup"
  reset_guard
  echo ">>> Done (file restored & guard reset)."
}

# 6) Guard: new listening port
port_test() {
  echo ">>> Opening port 9999 for ${DURATION}s..."
  python3 -m http.server 9999 --bind 127.0.0.1 &> /dev/null &
  pid=$!
  sleep "$DURATION"
  kill "$pid" 2>/dev/null || true
  wait "$pid" 2>/dev/null || true
  reset_guard
  echo ">>> Done (port closed & guard reset)."
}

# 7) Guard: zombie process
zombie_test() {
  echo ">>> Making a zombie process for ${DURATION}s..."
  ( sleep 1 & exec sleep "$DURATION" )
  reset_guard
  echo ">>> Done (guard reset)."
}

# 8) Guard: failed logins
failed_login_test() {
  echo ">>> Adding a failed login to auth_test.log..."
  line="Failed password for invalid user hacker from 1.2.3.4"
  echo "$line" >> "$AUTH_LOG"
  sleep 5
  grep -vF "$line" "$AUTH_LOG" > "$AUTH_LOG.tmp" && mv "$AUTH_LOG.tmp" "$AUTH_LOG"
  reset_guard
  echo ">>> Done (test entry removed & guard reset)."
}

# 9) Guard: unknown busy process
busy_process_test() {
  echo ">>> Unknown busy process for ${DURATION}s..."
  sha256sum /dev/zero > /dev/null &
  pid=$!
  sleep "$DURATION"
  kill "$pid" 2>/dev/null || true
  wait "$pid" 2>/dev/null || true
  reset_guard
  echo ">>> Done (process stopped & guard reset)."
}

# 10) Brain: rising CPU prediction
brain_test() {
  echo ">>> Testing Brain prediction with fake rising CPU history..."
  cp "$HISTORY_FILE" /tmp/hist.bak

  # build a fake history: 120 rows, 10 seconds apart, CPU rising from 55 to 72
  echo "time,cpu,mem,disk,load,temp,net_down,net_up" > "$HISTORY_FILE"
  now=$(date +%s)
  for (( i=0; i<=119; i++ )); do
    ts=$(date -d "@$((now - (119 - i) * 10))" "+%Y-%m-%d %H:%M:%S")
    cpu=$((55 + 17 * i / 119))
    echo "$ts,$cpu,50,40,1,45,0,0" >> "$HISTORY_FILE"
  done

  bash "$ROOT/brain/brain.sh" &
  pid=$!
  sleep 5
  kill "$pid" 2>/dev/null || true
  wait "$pid" 2>/dev/null || true
  echo ">>> prediction.json:"
  cat "$PREDICTION_FILE"
  echo ""
  mv /tmp/hist.bak "$HISTORY_FILE"
  echo ">>> Done (real history.csv restored)."
}

# 11) Disk spike
disk_test() {
  free_mb=$(df -Pm "$ROOT" | awk 'NR==2 {print $4}')
  if [ "$free_mb" -lt 4096 ]; then
    echo ">>> Skipping disk test: only ${free_mb} MB free on $ROOT (need at least 4096 MB)."
  else
    echo ">>> Disk spike (3 GB) for ${DURATION}s..."
    dd if=/dev/zero of="$TMP_DISK" bs=1M count=3072 conv=fdatasync status=none
    sleep "$DURATION"
    rm -f "$TMP_DISK"
    echo ">>> Done (temp file removed)."
  fi
}

# main menu loop (runs one test at a time)
while true; do
  echo ""
  echo "=== sys_pet Demo ==="
  echo "1) CPU + Load spike"
  echo "2) Download spike"
  echo "3) Upload spike"
  echo "4) RAM spike (512 MB)"
  echo "5) Guard: treasure log touched"
  echo "6) Guard: new listening port"
  echo "7) Guard: zombie process"
  echo "8) Guard: failed logins"
  echo "9) Guard: unknown busy process"
  echo "10) Brain: rising CPU prediction"
  echo "11) Disk spike (3 GB write + usage)"
  echo "0) Exit"
  read -p "Choose a test: " choice

  if [ "$choice" = "0" ]; then
    echo "Bye!"
    break
  elif [ "$choice" = "1" ]; then
    cpu_load_test
  elif [ "$choice" = "2" ]; then
    download_test
  elif [ "$choice" = "3" ]; then
    upload_test
  elif [ "$choice" = "4" ]; then
    ram_test
  elif [ "$choice" = "5" ]; then
    watched_file_test
  elif [ "$choice" = "6" ]; then
    port_test
  elif [ "$choice" = "7" ]; then
    zombie_test
  elif [ "$choice" = "8" ]; then
    failed_login_test
  elif [ "$choice" = "9" ]; then
    busy_process_test
  elif [ "$choice" = "10" ]; then
    brain_test
  elif [ "$choice" = "11" ]; then
    disk_test
  else
    echo "Invalid option."
  fi
done