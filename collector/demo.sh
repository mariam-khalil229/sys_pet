#!/bin/bash
# Interactive stress test / demo script for sys_pet (collect.sh + guard.sh + brain.sh)

DURATION=20
LOAD_DURATION=60
BETWEEN_WAIT=5

# Find the project folder (works from the project root or from a sub folder)
ROOT=$(cd "$(dirname "$0")" && pwd)
if [ ! -d "$ROOT/guard" ]; then
  ROOT=$(cd "$ROOT/.." && pwd)
fi
WATCH_FILE="$ROOT/guard/watched.txt"
AUTH_LOG="$ROOT/guard/auth_test.log"
HISTORY_FILE="$ROOT/history/history.csv"
PREDICTION_FILE="$ROOT/web/prediction.json"
TMP_DISK="$ROOT/.sys_pet_disk_test.bin"

# Always clean up the disk test file and any background jobs on exit or Ctrl+C
trap 'kill $(jobs -p) 2>/dev/null; rm -f "$TMP_DISK"' EXIT INT TERM

while true; do
  echo ""
  echo "=== sys_pet Demo ==="
  echo "1) CPU + Load spike"
  echo "2) Download spike"
  echo "3) RAM spike (512 MB)"
  echo "4) Guard: treasure log touched"
  echo "5) Guard: new listening port"
  echo "6) Guard: zombie process"
  echo "7) Guard: failed logins"
  echo "8) Guard: unknown busy process"
  echo "9) Brain: rising CPU prediction"
  echo "10) Disk spike (3 GB write + usage)"
  echo "11) Run all in a row"
  echo "0) Exit"
  read -p "Choose a test: " choice

  if [ "$choice" = "0" ]; then
    echo "Bye!"
    break
  fi

  tests=("$choice")
  if [ "$choice" = "11" ]; then
    tests=(1 2 3 4 5 6 7 8 9 10)
  fi

  for t in "${tests[@]}"; do
    if [ "$t" = "1" ]; then
      echo ">>> CPU & Load (12 workers) for ${LOAD_DURATION}s..."
      for i in $(seq 1 12); do
        yes > /dev/null &
      done
      sleep "$LOAD_DURATION"
      kill $(jobs -p)
      wait
      echo ">>> Done."

    elif [ "$t" = "2" ]; then
      echo ">>> Download for up to ${DURATION}s..."
      curl --silent --output /dev/null --max-time "$DURATION" "https://speed.cloudflare.com/__down?bytes=25000000"
      echo ">>> Done."

    elif [ "$t" = "3" ]; then
      echo ">>> RAM 512 MB for ${DURATION}s..."
      data=$(head -c $((512 * 1024 * 1024)) /dev/zero | tr '\0' 'x')
      sleep "$DURATION"
      data=""
      echo ">>> Done."

    elif [ "$t" = "4" ]; then
      echo ">>> Changing watched.txt for ${DURATION}s..."
      cp "$WATCH_FILE" "$WATCH_FILE.backup"
      echo "someone was here" >> "$WATCH_FILE"
      sleep "$DURATION"
      cp "$WATCH_FILE.backup" "$WATCH_FILE"
      rm "$WATCH_FILE.backup"
      echo ">>> Done (file restored)."

    elif [ "$t" = "5" ]; then
      echo ">>> Opening port 9999 for ${DURATION}s..."
      python3 -m http.server 9999 --bind 127.0.0.1 &> /dev/null &
      sleep "$DURATION"
      kill $(jobs -p)
      wait
      echo ">>> Done."

    elif [ "$t" = "6" ]; then
      echo ">>> Making a zombie process for ${DURATION}s..."
      ( sleep 1 & exec sleep "$DURATION" )
      echo ">>> Done."

    elif [ "$t" = "7" ]; then
      echo ">>> Adding a failed login to auth_test.log..."
      echo "Failed password for invalid user hacker from 1.2.3.4" >> "$AUTH_LOG"
      sleep 5
      echo ">>> Done (the alert stays in alerts.log)."

    elif [ "$t" = "8" ]; then
      echo ">>> Unknown busy process for ${DURATION}s..."
      sha256sum /dev/zero > /dev/null &
      sleep "$DURATION"
      kill $(jobs -p)
      wait
      echo ">>> Done."

    elif [ "$t" = "9" ]; then
      echo ">>> Testing Brain prediction with fake rising CPU history..."
      cp "$HISTORY_FILE" /tmp/hist.bak
      python3 - "$HISTORY_FILE" <<'EOF'
import sys, time
path = sys.argv[1]
with open(path, "w") as f:
    f.write("time,cpu,mem,disk,load,temp,net_down,net_up\n")
    now = int(time.time())
    for i in range(66):
        ts = time.strftime("%Y-%m-%d %H:%M:%S", time.localtime(now - (65 - i) * 10))
        cpu = int(55 + (17 * i / 65))
        f.write(f"{ts},{cpu},50,40,1,45,0,0\n")
EOF
      bash "$ROOT/brain/brain.sh" &
      sleep 5
      kill $(jobs -p) 2> /dev/null
      wait 2> /dev/null
      echo ">>> prediction.json:"
      cat "$PREDICTION_FILE"
      echo ""
      mv /tmp/hist.bak "$HISTORY_FILE"
      echo ">>> Done (real history.csv restored)."

    elif [ "$t" = "10" ]; then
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

    else
      echo "Invalid option."
    fi

    if [ "$choice" = "11" ] && [ "$t" != "10" ]; then
      echo ">>> Waiting ${BETWEEN_WAIT}s before next test..."
      sleep "$BETWEEN_WAIT"
    fi
  done
done