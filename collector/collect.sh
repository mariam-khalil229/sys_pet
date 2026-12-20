#!/bin/bash
# Measures the system every INTERVAL seconds from WSL.

# Find the project folder and load settings
SCRIPT_DIR=$(dirname "$0")
ROOT=$(cd "$SCRIPT_DIR/.." && pwd)
source "$ROOT/config.sh"

# Load InfluxDB settings from .env if present
if [ -f "$ROOT/.env" ]; then
  source "$ROOT/.env"
fi

HISTORY="$ROOT/history/history.csv"
STATUS="$ROOT/web/status.json"
ALERTS="$ROOT/web/alerts.log"

mkdir -p "$ROOT/history" "$ROOT/web"

# Create the CSV header if the history file does not exist yet
if [ ! -f "$HISTORY" ]; then
  echo "time,cpu,mem,disk,load,temp,net_down,net_up" > "$HISTORY"
fi

# Function to append a timestamped alert message
alert() {
  now_alert=$(date '+%F %T')
  echo "$now_alert | $1" >> "$ALERTS"
}

# Function to send one reading to InfluxDB (skipped if .env is missing)
send_to_influx() {
  if [ -n "$INFLUX_URL" ] && [ -n "$INFLUX_TOKEN" ]; then
    line="syspet,host=windows cpu=${cpu},mem=${mem},disk=${disk},load=${load},temp=${temp},net_down=${net_down},net_up=${net_up}"
    curl --silent --request POST \
      "${INFLUX_URL}/api/v2/write?org=${INFLUX_ORG}&bucket=${INFLUX_BUCKET}&precision=s" \
      --header "Authorization: Token ${INFLUX_TOKEN}" \
      --header "Content-Type: text/plain; charset=utf-8" \
      --data-raw "$line" > /dev/null
  fi
}

cpu_usage() {
  # first line of /proc/stat: cpu user nice system idle ...
  read label user nice system idle rest < /proc/stat
  total1=$((user + nice + system + idle))
  idle1=$idle

  sleep 1

  read label user nice system idle rest < /proc/stat
  total2=$((user + nice + system + idle))
  idle2=$idle

  total=$((total2 - total1))
  idle=$((idle2 - idle1))

  if [ "$total" -le 0 ]; then
    echo "1"
  else
    val=$(( (total - idle) * 100 / total ))
    if [ "$val" -lt 1 ]; then
      val=1
    fi
    echo "$val"
  fi
}

# Function to read WSL RAM usage percentage
mem_usage() {
  total=$(free | grep Mem | tr -s ' ' | cut -d' ' -f2)
  avail=$(free | grep Mem | tr -s ' ' | cut -d' ' -f7)
  if [ -z "$total" ] || [ "$total" -eq 0 ] || [ -z "$avail" ]; then
    val=0
  else
    val=$(( (total - avail) * 100 / total ))
  fi
  echo "$val"
}

# Function to read WSL disk usage percentage (out of a 20 GB cap)
disk_usage() {
  total=20480
  used=$(df -Pm / | tail -n 1 | tr -s ' ' | cut -d' ' -f3)
  if [ -z "$total" ] || [ "$total" -eq 0 ] || [ -z "$used" ]; then
    val=0
  else
    val=$(( used * 100 / total ))
    if [ "$val" -gt 100 ]; then
      val=100
    fi
  fi
  echo "$val"
}

# Function to read WSL 1-minute load average as an integer
win_load() {
  val=$(cat /proc/loadavg | cut -d'.' -f1)
  if [ -z "$val" ]; then
    val=0
  fi
  echo "$val"
}

# Function to read WSL download and upload speeds in KB/s (bytes in 1 second)
win_net() {
  iface=$(ip -4 route show default | cut -d' ' -f5)
  if [ -z "$iface" ]; then
    iface="eth0"
  fi

  line1=$(grep " $iface:" /proc/net/dev | tr -s ' ')
  rx1=$(echo "$line1" | cut -d' ' -f3)
  tx1=$(echo "$line1" | cut -d' ' -f11)

  sleep 1

  line2=$(grep " $iface:" /proc/net/dev | tr -s ' ')
  rx2=$(echo "$line2" | cut -d' ' -f3)
  tx2=$(echo "$line2" | cut -d' ' -f11)

  down=$(( (rx2 - rx1) / 1024 ))
  up=$(( (tx2 - tx1) / 1024 ))
  echo "$down $up"
}

# read the temperature from a file (prints -1 if the file is missing or not a number)
win_temp() {
  latest=$(ls -t /mnt/c/SysPetTemp/*.csv 2> /dev/null | head -n 1)
  if [ -z "$latest" ] || [ ! -f "$latest" ]; then
    echo "-1"
    return
  fi

  now_sec=$(date +%s)
  file_sec=$(stat -c %Y "$latest")
  age=$((now_sec - file_sec))

  # Return -1 if the file has not been modified in the last 60 seconds
  if [ "$age" -gt 60 ]; then
    echo "-1"
    return
  fi

  val=$(tail -n 1 "$latest" | cut -d',' -f2 | tr -d '[:space:]')
  if [ ! -z "$val" ] && [ "$val" -eq "$val" ] 2> /dev/null; then
    echo $((val / 1000))
  else
    echo "-1"
  fi
}

# Track previous alert states so the log is not spammed
cpu_state="ok"
disk_state="ok"
load_state="ok"
net_down_state="ok"
net_up_state="ok"

while true; do
  now=$(date '+%F %T')
  cpu=$(cpu_usage)
  mem=$(mem_usage)
  disk=$(disk_usage)
  load=$(win_load)
  temp=$(win_temp)
  read net_down net_up <<< "$(win_net)"

  # 1) Save to the history CSV file
  echo "$now,$cpu,$mem,$disk,$load,$temp,$net_down,$net_up" >> "$HISTORY"

  # 1b) Send the same reading to InfluxDB
  send_to_influx

  # 2) Check alerts (only trigger when a threshold is crossed)
  if [ "$cpu" -ge "$CPU_TIRED" ]; then
    if [ "$cpu_state" = "ok" ]; then
      alert "Brr, the currents are too busy: CPU ${cpu}%"
    fi
    cpu_state="high"
  else
    cpu_state="ok"
  fi

  if [ "$disk" -ge "$DISK_HUNGRY" ]; then
    if [ "$disk_state" = "ok" ]; then
      alert "My tank feels cramped: disk ${disk}%"
    fi
    disk_state="full"
  else
    disk_state="ok"
  fi

  if [ "$load" -ge "$LOAD_TIRED" ]; then
    if [ "$load_state" = "ok" ]; then
      alert "Load average is high: $load"
    fi
    load_state="high"
  else
    load_state="ok"
  fi

  if [ "$net_down" -ge "$NET_DOWN_HIGH" ]; then
    if [ "$net_down_state" = "ok" ]; then
      alert "Heavy download traffic near my port: ${net_down} KB/s"
    fi
    net_down_state="high"
  else
    net_down_state="ok"
  fi

  if [ "$net_up" -ge "$NET_UP_HIGH" ]; then
    if [ "$net_up_state" = "ok" ]; then
      alert "Heavy upload traffic near my port: ${net_up} KB/s"
    fi
    net_up_state="high"
  else
    net_up_state="ok"
  fi

  # 3) Write status.json for the web page
printf '{"time":"%s","cpu":%d,"mem":%d,"disk":%d,"load":%d,"temp":%d,"net_down":%d,"net_up":%d,"pet":"%s","cpu_tired":%d,"mem_tired":%d,"load_tired":%d,"disk_hungry":%d,"temp_fever":%d,"net_down_high":%d,"net_up_high":%d,"sleep_cpu":%d}\n' \
  "$now" "$cpu" "$mem" "$disk" "$load" "$temp" "$net_down" "$net_up" \
  "$PET_NAME" "$CPU_TIRED" "$MEM_TIRED" "$LOAD_TIRED" "$DISK_HUNGRY" \
  "$TEMP_FEVER" "$NET_DOWN_HIGH" "$NET_UP_HIGH" "$SLEEP_CPU" > "$STATUS.tmp"
mv "$STATUS.tmp" "$STATUS"

  sleep "$INTERVAL"
done