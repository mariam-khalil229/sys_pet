# stop.sh - stops background processes recorded in .pids

cd "$(dirname "$0")"
if [ -f .pids ]; then
  while read -r pid; do
    if [ -n "$pid" ]; then
      kill "$pid" 2>/dev/null || true
    fi
  done < .pids
  rm -f .pids
  echo "SysPet stopped."
else
  echo "Nothing is running."
fi
