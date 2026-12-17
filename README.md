# SysPet — Kip the Krill

SysPet is a team project built around **Kip**, a little krill living in an underwater web dashboard whose mood changes based on how your system is running. Instead of using Docker or heavy services, the project runs with shell scripts and plain text, CSV, and JSON files so everything stays simple and easy to inspect.

## What Kip & The Dashboard Do

- **Moods & Reactions:** Kip reacts to system activity with different expressions, animations, and sounds, including `happy`, `sleeping`, `tired`, `hungry`, `feverish`, `scared`, and `worried`.
- **Day & Night Habitat:** The underwater backdrop shifts automatically with the time of day—a brighter reef during daytime hours (`06:00–17:59`) and a deeper trench at night (`18:00–05:59`).
- **Telemetry & Alerts:** A side panel shows system stats (CPU, load, memory, and disk) alongside recent alerts, while Kip's sleep state only kicks in after sustained calm checks (`calmCount >= 30`, or 60 seconds at 2-second polling).
- **File-Based Pipeline:** Scripts read system stats, save history and status files (`history/history.csv`, `web/status.json`, `web/alerts.log`), and let the browser page update Kip's state.

## Team & Who Drew Which Face

- **Project / Collector & Base Krill:** Mariam Khalil (`mariam-khalil229`) — set up the project structure, collector/config scripts, and the base krill with `happy` and `sleeping` moods.
- **Face UI, Layout & Extra Moods:** Nour Sherif (`nour-sherif1`) — worked on the `face` UI files (`web/`), documentation, and added `scared` and `worried` moods.
- **Additional Moods:** Hana Hamdy (`hana28414`) — added `tired`, `hungry`, and `feverish` moods.

## How to Run It

1. **Set up config & collector:** Check `config.sh` and run `collector/collect.sh` (from WSL/Linux or your shell environment) so `web/status.json`, `web/alerts.log`, and `history/history.csv` get populated.
2. **Start a local web server:** From the project root, serve the `web` folder:

   ```bash
   python3 -m http.server 8000 --directory web
