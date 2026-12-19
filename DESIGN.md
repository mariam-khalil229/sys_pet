# decisions.md — Kip (SysPet)

## A — Log format
- CSV with a header (`time,cpu,mem,disk,load,temp,net_down,net_up`) in `history/history.csv`, comma-separated. If `.env` has InfluxDB info, `collect.sh` can send data there too.
- Easy to slice for `brain.sh` and `report.sh`, and everything stays in one place.

## B — Thresholds
From `config.sh` (checked every `INTERVAL=5` seconds) and our `bash collector/demo.sh` runs:
- CPU: idles around ___%, so `tired` starts at `CPU_TIRED=50`%.
- Disk: usually ___% full, so `hungry` starts at `DISK_HUNGRY=20`%.
- Load: idles around ___, so `tired` also kicks in at `LOAD_TIRED=10`.
- Fever: temp idles around ___ °C (from `TEMP_FILE="/mnt/c/SysPetTemp/temp.txt"` via LibreHardwareMonitor), so `feverish` starts at `TEMP_FEVER=100` °C—only when `temp` isn't `-1`. Or process count around ___ if we don't have the bridge running.
- Memory: `MEM_TIRED=10`% (honestly pretty low, we should check if WSL2 usually sits higher so it's not stuck tired).
- Network: `NET_DOWN_HIGH=50` and `NET_UP_HIGH=50` KB/s—heavy traffic pushes Kip toward `feverish`.
- Sleep: `SLEEP_CPU=0`% (basically never hits 0 on its own, so sleep is really about idle time).
- Guard alerts: if something sketchy happens (watched file touched, new port, zombie process, failed logins, weird busy process), Kip jumps straight to `scared`.

## C — Personality
- Kip (the little krill) on `http://localhost:8080`. Short, expressive status vibes, and when downloads/uploads spike, Kip gets `feverish`. Guard alerts override everything with `scared`.

## D — Extra metric & mood
- `temp` comes from `/mnt/c/SysPetTemp/temp.txt` (`TEMP_FILE` in `config.sh`), fed by LibreHardwareMonitor on Windows so we're all using the same setup instead of mixing Core Temp and BIOS ACPI zones. If it's missing, it falls back to `-1` (`N/A`) so we don't get fake fevers.
- Guard checks (zombies, open ports, watched files, failed logins, busy processes) feed into `scared` / `feverish`.

## E — Report style
- The report renders right inside the main `http://localhost:8080` page, keeping the day/night `background/*.png` look, summary cards, inline CPU bars, and `↓ / ↑ KB/s` table in one place.
