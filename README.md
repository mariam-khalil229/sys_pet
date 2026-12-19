# Kip (the little krill) - SysPet
Team: Mariam Khalil (mariam-khalil229), Nour Sherif (nour-sherif1), Hana Hamdy (hana28414)

## Who owns what
- Mariam Khalil (mariam-khalil229) — Senses (collector): built and maintained the WSL2 telemetry collector (`collector/collect.sh`), CSV/InfluxDB logging, and initial temperature bridge plumbing.
- Nour Sherif (nour-sherif1) — Face (web, Git): handled the dashboard UI (`web/`), mood rendering, and report integration.
- Hana Hamdy (hana28414) — Brain & Guard dog: owns the prediction/brain logic and guard-dog monitoring scripts.

## Who drew which face
- Mariam Khalil: happy, sleeping
- Nour Sherif: tired, hungry, feverish
- Hana Hamdy: scared, worried

## How to run
bash start.sh            # starts the local server on http://localhost:8080, collector, brain, guard, and 60s report refresh (tracks PIDs in .pids; optional .env for InfluxDB)
bash stop.sh             # stops all background processes started by start.sh and cleans up
bash collector/demo.sh   # interactive stress-test menu for collector, guard, and brain (single checks or all 10 in a row)

## Needs
git, python3, gawk, iproute2 (ss), procps, curl
