#!/bin/bash
# Interactive stress test / demo script for sys_pet (collect.sh + guard.sh + brain.sh)

# settings (variables: no spaces around =)
DURATION=20

#find the project folder
# works from the project root or from a sub folder
ROOT=$(cd "$(dirname "$0")" && pwd)
if [ ! -d "$ROOT/guard" ]; then
  ROOT=$(cd "$ROOT/.." && pwd)
fi
WATCH_FILE="$ROOT/guard/watched.txt"
AUTH_LOG="$ROOT/guard/auth_test.log"
HISTORY_FILE="$ROOT/history/history.csv"
PREDICTION_FILE="$ROOT/web/prediction.json"
<<<<<<< Updated upstream
=======
TMP_DISK="$ROOT/.sys_pet_disk_test.bin"

# always clean up the disk test file and any background jobs on exit or Ctrl+C
trap 'kill $(jobs -p) 2>/dev/null; rm -f "$TMP_DISK"' EXIT INT TERM
>>>>>>> Stashed changes

# ---------- main menu loop ----------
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
  echo "10) Run all in a row"
  echo "0) Exit"
  read -p "Choose a test: " choice

  if [ "$choice" = "0" ]; then
    echo "Bye!"
    break
  fi

  # an array of the tests to run
  tests=("$choice")
<<<<<<< Updated upstream
  if [ "$choice" = "10" ]; then
    tests=(1 2 3 4 5 6 7 8 9)
=======
  if [ "$choice" = "11" ]; then
    tests=({1..10})
>>>>>>> Stashed changes
  fi

  for t in "${tests[@]}"; do

    # ----- 1) CPU + Load -----
    if [ "$t" = "1" ]; then
<<<<<<< Updated upstream
      echo ">>> CPU & Load for ${DURATION}s..."
      for i in $(seq 1 $(nproc)); do
=======
      echo ">>> CPU & Load (12 workers) for ${LOAD_DURATION}s..."
      for i in {1..12}; do
>>>>>>> Stashed changes
        yes > /dev/null &
      done
      sleep "$DURATION"
      kill $(jobs -p)
      wait
      echo ">>> Done."

    # ----- 2) Download -----
    elif [ "$t" = "2" ]; then
      echo ">>> Download for up to ${DURATION}s..."
      curl --silent --output /dev/null --max-time "$DURATION" "https://speed.cloudflare.com/__down?bytes=25000000"
      echo ">>> Done."

    # ----- 3) RAM -----
    elif [ "$t" = "3" ]; then
      echo ">>> RAM 512 MB for ${DURATION}s..."
      data=$(head -c $((512 * 1024 * 1024)) /dev/zero | tr '\0' 'x')
      sleep "$DURATION"
      data=""
      echo ">>> Done."

    # ----- 4) Guard: treasure log touched -----
    elif [ "$t" = "4" ]; then
      echo ">>> Changing watched.txt for ${DURATION}s..."
      cp "$WATCH_FILE" "$WATCH_FILE.backup"
      echo "someone was here" >> "$WATCH_FILE"
      sleep "$DURATION"
      cp "$WATCH_FILE.backup" "$WATCH_FILE"
      rm "$WATCH_FILE.backup"
      echo ">>> Done (file restored)."

    # ----- 5) Guard: new listening port -----
    elif [ "$t" = "5" ]; then
      echo ">>> Opening port 9999 for ${DURATION}s..."
      python3 -m http.server 9999 --bind 127.0.0.1 &> /dev/null &
      sleep "$DURATION"
      kill $(jobs -p)
      wait
      echo ">>> Done."

    # ----- 6) Guard: zombie process -----
    elif [ "$t" = "6" ]; then
      echo ">>> Making a zombie process for ${DURATION}s..."
      ( sleep 1 & exec sleep "$DURATION" )
      echo ">>> Done."

    # ----- 7) Guard: failed logins -----
    elif [ "$t" = "7" ]; then
      echo ">>> Adding a failed login to auth_test.log..."
      echo "Failed password for invalid user hacker from 1.2.3.4" >> "$AUTH_LOG"
      sleep 5
      echo ">>> Done (the alert stays in alerts.log)."

    # ----- 8) Guard: unknown busy process -----
    elif [ "$t" = "8" ]; then
      echo ">>> Unknown busy process for ${DURATION}s..."
      sha256sum /dev/zero > /dev/null &
      sleep "$DURATION"
      kill $(jobs -p)
      wait
      echo ">>> Done."

    # ----- 9) Brain: rising CPU prediction -----
    elif [ "$t" = "9" ]; then
      echo ">>> Testing Brain prediction with fake rising CPU history..."
      cp "$HISTORY_FILE" /tmp/hist.bak

      # build a fake history: 66 rows, 10 seconds apart, CPU rising from 55 to 72
      echo "time,cpu,mem,disk,load,temp,net_down,net_up" > "$HISTORY_FILE"
      now=$(date +%s)
      for (( i=0; i<=65; i++ )); do
        ts=$(date -d "@$((now - (65 - i) * 10))" "+%Y-%m-%d %H:%M:%S")
        cpu=$((55 + 17 * i / 65))
        echo "$ts,$cpu,50,40,1,45,0,0" >> "$HISTORY_FILE"
      done

      bash "$ROOT/brain/brain.sh" &
      sleep 5
      kill $(jobs -p) 2> /dev/null
      wait 2> /dev/null
      echo ">>> prediction.json:"
      cat "$PREDICTION_FILE"
      echo ""
      mv /tmp/hist.bak "$HISTORY_FILE"
      echo ">>> Done (real history.csv restored)."

<<<<<<< Updated upstream
    else
      echo "Invalid option."
    fi
=======
    # ----- 10) Disk spike -----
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

    # wait between tests when running all (not after the last one)
    if [ "$choice" = "11" ] && [ "$t" -ne 10 ]; then
      echo ">>> Waiting ${BETWEEN_WAIT}s before next test..."
      sleep "$BETWEEN_WAIT"
    fi
>>>>>>> Stashed changes
  done
done