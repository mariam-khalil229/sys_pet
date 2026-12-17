# start.sh - starts the web server, collector, brain, and guard dog

cd "$(dirname "$0")"
bash stop.sh >/dev/null 2>&1
mkdir -p logs
: > .pids

python3 -m http.server 8080 --directory web > logs/web.out 2>&1 &
echo $! >> .pids
sleep 1

bash collector/collect.sh > logs/collector.out 2>&1 &
echo $! >> .pids

if [ -f "brain/brain.sh" ]; then
  bash brain/brain.sh > logs/brain.out 2>&1 &
  echo $! >> .pids
fi

if [ -f "guard/guard.sh" ]; then
  bash guard/guard.sh > logs/guard.out 2>&1 &
  echo $! >> .pids
fi

echo "SysPet is running! Open http://localhost:8080 in your browser."
echo "To stop it, run: bash stop.sh"
