#!/bin/sh
# Tägliche Sicherung der Datenbank von kos-events. Läuft per cron auf dem Server
# (siehe docs/deployment.md). Sicherungen älter als 30 Tage werden gelöscht,
# aber nur nach einem erfolgreichen Lauf.
set -u
umask 077

APP="$HOME/kos-events"
DIR="$APP/backups"
LOG="$DIR/backup.log"
NAME="taeglich-$(date +%F-%H%M).sql.gz"
RAW="$DIR/.laufend.sql"

mkdir -p "$DIR"
cd "$APP" || exit 1

log() { echo "$(date '+%F %T') $*" >> "$LOG"; }

# docker compose exec schlägt auf sirius gelegentlich fehl, deshalb mehrere Versuche.
ok=0
for versuch in 1 2 3; do
  if timeout 300 docker compose exec -T db pg_dump -U kos_events kos_events_production > "$RAW" 2>> "$LOG" &&
     tail -n 10 "$RAW" | grep -q "PostgreSQL database dump complete"; then
    ok=1
    break
  fi
  log "Versuch $versuch fehlgeschlagen"
  sleep 60
done

if [ "$ok" = 1 ] && gzip -c "$RAW" > "$DIR/$NAME" && gzip -t "$DIR/$NAME"; then
  log "OK $NAME $(wc -c < "$DIR/$NAME") Bytes"
  rm -f "$DIR/.laufend.sql" "$DIR/LETZTER-FEHLER"
  find "$DIR" -maxdepth 1 -type f -name '*.sql.gz' -mtime +29 -delete
  status=0
else
  log "FEHLER: keine Sicherung erstellt"
  date '+%F %T Sicherung fehlgeschlagen, siehe backup.log' > "$DIR/LETZTER-FEHLER"
  rm -f "$DIR/.laufend.sql"
  status=1
fi

# Protokoll kurz halten
tail -n 300 "$LOG" > "$LOG.neu" && mv "$LOG.neu" "$LOG"
exit $status
