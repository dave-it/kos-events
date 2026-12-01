#!/bin/sh
# Lädt ein Image und bricht ab, sobald der Server oder eine Nachbarseite leidet.
# Läuft auf sirius, gestartet von bin/deploy-sirius. Anlass: Am 28.11.2026 hing dort bei einem
# "docker pull" der ganze Server samt der anderen Seiten bis zum Neustart.
#
# Aufruf: sh pull-watch.sh <image>
# Die letzte Zeile der Ausgabe ist immer "ENDE exit=N":
#   0 = Image ist da, 75 = vom Wächter abgebrochen, sonst Fehler von "docker pull".
set -u

IMAGE="$1"
NEIGHBOR_URL="${NEIGHBOR_URL:-http://127.0.0.1:3010/}" # skate-cross.at
MAX_LOAD="${MAX_LOAD:-12}"
MAX_SECONDS="${MAX_SECONDS:-1200}"
INTERVAL="${INTERVAL:-5}"
LOADAVG_FILE="${LOADAVG_FILE:-/proc/loadavg}"
PULL_LOG="${PULL_LOG:-$HOME/kos-events/pull.log}"

finish() { echo "ENDE exit=$1"; exit "$1"; }
current_load() { cut -d' ' -f1 "$LOADAVG_FILE"; }
too_busy() { [ "$(current_load | cut -d. -f1)" -ge "$MAX_LOAD" ]; }
neighbor_up() { curl -s -m 8 -o /dev/null "$NEIGHBOR_URL"; }

if timeout 30 docker image inspect "$IMAGE" > /dev/null 2>&1; then
  echo "Image ist schon da"
  : > "$PULL_LOG"
  finish 0
fi

# Gar nicht erst anfangen, wenn es dem Server schon schlecht geht.
if too_busy; then
  echo "ABBRUCH: Last $(current_load), Download nicht gestartet"
  finish 75
fi
if ! neighbor_up && ! { sleep "$INTERVAL"; neighbor_up; } && ! { sleep "$INTERVAL"; neighbor_up; }; then
  echo "ABBRUCH: $NEIGHBOR_URL antwortet nicht, Download nicht gestartet"
  finish 75
fi

docker pull "$IMAGE" > "$PULL_LOG" 2>&1 &
PID=$!
started=$(date +%s)
failures=0

while kill -0 "$PID" 2> /dev/null; do
  if neighbor_up; then failures=0; else failures=$((failures + 1)); fi
  echo "$(date +%T) Last=$(current_load) frei_MB=$(free -m 2> /dev/null | awk 'NR==2{print $7}') Nachbar_Fehler=$failures"

  reason=""
  if too_busy; then reason="Last $(current_load)"; fi
  if [ "$failures" -ge 3 ]; then reason="$NEIGHBOR_URL antwortet nicht"; fi
  if [ $(($(date +%s) - started)) -ge "$MAX_SECONDS" ]; then reason="Zeitlimit von $MAX_SECONDS Sekunden"; fi

  # Ein inzwischen fertiger Download wird nicht mehr abgebrochen.
  if [ -n "$reason" ] && kill -0 "$PID" 2> /dev/null; then
    echo "ABBRUCH: $reason"
    kill "$PID" 2> /dev/null
    sleep "$INTERVAL"
    kill -9 "$PID" 2> /dev/null
    finish 75
  fi
  sleep "$INTERVAL"
done

wait "$PID"
finish $?
