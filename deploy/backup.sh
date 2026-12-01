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

# Datenbank: Rohdatei komprimieren und prüfen.
db_ok=0
if [ "$ok" = 1 ] && gzip -c "$RAW" > "$DIR/$NAME" && gzip -t "$DIR/$NAME"; then
  db_ok=1
  log "OK $NAME $(wc -c < "$DIR/$NAME") Bytes"
else
  rm -f "$DIR/$NAME"
  log "FEHLER: keine Datenbanksicherung erstellt"
fi
rm -f "$RAW"

# Hochgeladene Dateien (z. B. Verzichtserklärungen) liegen im Volume "storage" des Web-Containers.
STORE_NAME="dateien-$(date +%F-%H%M).tar.gz"
files_ok=0
if timeout 300 docker compose exec -T web tar -czf - -C /rails storage > "$DIR/$STORE_NAME" 2>> "$LOG" && gzip -t "$DIR/$STORE_NAME"; then
  files_ok=1
  log "OK $STORE_NAME $(wc -c < "$DIR/$STORE_NAME") Bytes"
else
  rm -f "$DIR/$STORE_NAME"
  log "FEHLER: Dateien nicht gesichert"
fi

# Alte Sicherungen werden nur nach einem vollständig erfolgreichen Lauf gelöscht.
if [ "$db_ok" = 1 ] && [ "$files_ok" = 1 ]; then
  rm -f "$DIR/LETZTER-FEHLER"
  find "$DIR" -maxdepth 1 -type f \( -name '*.sql.gz' -o -name 'dateien-*.tar.gz' \) -mtime +29 -delete
  status=0
else
  date '+%F %T Sicherung fehlgeschlagen, siehe backup.log' > "$DIR/LETZTER-FEHLER"
  status=1
fi

# Protokoll kurz halten
tail -n 300 "$LOG" > "$LOG.neu" && mv "$LOG.neu" "$LOG"
exit $status
