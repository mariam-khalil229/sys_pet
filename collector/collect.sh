#!/bin/bash
#Measures the Windows host every INTERVAL seconds from WSL.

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
  echo "time,cpu,mem,disk,load,temp,procs" > "$HISTORY"
fi

# Function to append a timestamped alert message
alert() {
  now_alert=$(date '+%F %T')
  echo "$now_alert | $1" >> "$ALERTS"
}

# Function to send one reading to InfluxDB (skipped if .env is missing)
send_to_influx() {
  if [ -n "$INFLUX_URL" ] && [ -n "$INFLUX_TOKEN" ]; then
    line="syspet,host=windows cpu=${cpu},mem=${mem},disk=${disk},load=${load},temp=${temp},procs=${procs}"
    curl -s -X POST "${INFLUX_URL}/api/v2/write?org=${INFLUX_ORG}&bucket=${INFLUX_BUCKET}&precision=s" \
      -H "Authorization: Token ${INFLUX_TOKEN}" \
      -H "Content-Type: text/plain; charset=utf-8" \
      --data-raw "$line" > /dev/null
  fi
}

# Function to read Windows CPU usage percentage
cpu_usage() {
  val=$(powershell.exe -NoProfile -Command "[int](Get-CimInstance Win32_Processor | Measure-Object -Property LoadPercentage -Average).Average" 2>/dev/null | tr -d '\r')
  if [ -z "$val" ]; then
    val=0
  fi
  echo "$val"
}

# Function to read Windows RAM usage percentage
mem_usage() {
  val=$(powershell.exe -NoProfile -Command '$os = Get-CimInstance Win32_OperatingSystem; [int](($os.TotalVisibleMemorySize - $os.FreePhysicalMemory) * 100 / $os.TotalVisibleMemorySize)' 2>/dev/null | tr -d '\r')
  if [ -z "$val" ]; then
    val=0
  fi
  echo "$val"
}

# Function to read Windows processor queue length (closest equivalent to load average)
win_load() {
  val=$(powershell.exe -NoProfile -Command "(Get-CimInstance Win32_PerfFormattedData_PerfOS_System).ProcessorQueueLength" 2>/dev/null | tr -d '\r')
  if [ -z "$val" ]; then
    val=0
  fi
  echo "$val"
}

# Function to count running Windows processes
win_procs() {
  val=$(powershell.exe -NoProfile -Command "(Get-Process).Count" 2>/dev/null | tr -d '\r')
  if [ -z "$val" ]; then
    val=0
  fi
  echo "$val"
}

# read CPU temperature in Celsius (-1 if unavailable or not running as Admin)
win_temp() {
  val=$(powershell.exe -NoProfile -Command '$t = Get-CimInstance -Namespace root/wmi -ClassName MSAcpi_ThermalZoneTemperature -ErrorAction SilentlyContinue | Select-Object -First 1 -ExpandProperty CurrentTemperature; if ($t) { [int](($t / 10) - 273.15) } else { -1 }' 2>/dev/null | tr -d '\r')
  if [ -z "$val" ]; then
    val=-1
  fi
  echo "$val"
}

# Track previous alert states so the log is not spammed
cpu_state="ok"
disk_state="ok"
load_state="ok"

while true; do
  now=$(date '+%F %T')
  cpu=$(cpu_usage)
  mem=$(mem_usage)
  disk=$(df /mnt/c | awk 'NR==2 {gsub("%","",$5); print $5}')
  load=$(win_load)
  temp=$(win_temp)
  procs=$(win_procs)

  # 1) Save to the history CSV file
  echo "$now,$cpu,$mem,$disk,$load,$temp,$procs" >> "$HISTORY"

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

  if awk -v a="$load" -v b="$LOAD_TIRED" 'BEGIN {exit !(a>=b)}'; then
    if [ "$load_state" = "ok" ]; then
      alert "Load average is high: $load"
    fi
    load_state="high"
  else
    load_state="ok"
  fi

  # 3) Write status.json for the web page
  printf '{"time":"%s","cpu":%d,"mem":%d,"disk":%d,"load":%s,"temp":%d,"procs":%d,' \
    "$now" "$cpu" "$mem" "$disk" "$load" "$temp" "$procs" > "$STATUS.tmp"
  printf '"pet":"%s","cpu_tired":%d,"load_tired":%s,"disk_hungry":%d,' \
    "$PET_NAME" "$CPU_TIRED" "$LOAD_TIRED" "$DISK_HUNGRY" >> "$STATUS.tmp"
  printf '"temp_fever":%d,"procs_fever":%d,"sleep_cpu":%d}\n' \
    "$TEMP_FEVER" "$PROCS_FEVER" "$SLEEP_CPU" >> "$STATUS.tmp"
  mv "$STATUS.tmp" "$STATUS"

  sleep "$INTERVAL"
done