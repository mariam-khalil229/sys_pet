# Kip (the little krill) - SysPet
Team: Mariam Khalil (mariam-khalil229), Nour Sherif (nour-sherif1), Hana Hamdy (hana28414)

## Who owns what
- Senses (collector): Mariam Khalil (mariam-khalil229)
- Face (web, Git):   Nour Sherif (nour-sherif1)
- Brain:             Mariam Khalil / team (confirm exact owner)
- Guard dog:         Mariam Khalil / team (confirm exact owner)

## Who drew which face
happy: Mariam Khalil    tired: Hana Hamdy      hungry: Hana Hamdy      feverish: Hana Hamdy
scared: Nour Sherif     worried: Nour Sherif    sleeping: Mariam Khalil

## How to run
bash start.sh         then open http://localhost:8080
bash stop.sh          to stop

## Temperature bridge (optional, WSL2)
- Config: `TEMP_FILE="/mnt/c/SysPetTemp/temp.txt"` in `config.sh` (mounted at `/mnt/c/SysPetTemp/temp.txt`).
- Unified producer: LibreHardwareMonitor (WMI enabled) feeding an integer CPU °C value to `C:\SysPetTemp\temp.txt` via a scheduled task. Falls back to `-1` (`N/A`) when unavailable.

## Needs
git, python3, gawk, iproute2 (ss), procps, curl
