# Deployment auf sirius

nginx (Host, Port 80/443) -> `127.0.0.1:3012` -> Container `web` (Thruster/Puma, Solid Queue in Puma) -> Container `db` (Postgres 16).
Gebaut wird in GitHub Actions. Auf dem Server liegen in `~/kos-events` nur `docker-compose.yml`
und `.env` (Secrets, nicht im Git).

## Deploy
1. `git push` auf `main`. GitHub Actions (Workflow "CI") prüft und baut das Image nach
   `ghcr.io/dave-it/kos-events:<commit>`.
2. `bin/deploy-sirius` wartet auf das Image, lädt es unter Aufsicht (siehe unten), probiert den
   Containerstart, sichert die Datenbank (`~/kos-events/backups/`), startet und prüft `/up`.

Zurück auf einen älteren Stand: `git checkout <commit> && bin/deploy-sirius`
(Datenbank-Migrationen werden dabei nicht zurückgenommen). Dabei läuft das Skript aus dem alten
Commit. Stände bis einschließlich `7085a98` haben noch keinen Wächter.

### Wächter beim Laden des Images
Auf sirius hing bei einem `docker pull` schon einmal der ganze Server samt der anderen Seiten.
Deshalb lädt `deploy/pull-watch.sh` das Image und bricht ab,

- sobald die Last (`/proc/loadavg`) 12 erreicht,
- wenn skate-cross.at (`127.0.0.1:3010`) dreimal hintereinander nicht antwortet,
- oder nach 20 Minuten.

Ist Last oder Nachbarseite schon vorher auffällig, beginnt der Download gar nicht. Nach einem
Abbruch endet das Deploy, die laufende App bleibt unverändert. Erst den Server prüfen, dann erneut
starten. Protokolle: `~/kos-events/pull-watch.log` und `pull.log`.

Der Wächter läuft auf dem Server weiter, auch wenn die SSH-Verbindung abreißt. Er verringert das
Risiko, garantiert aber nichts: Hängt der Server selbst, kann auch der Wächter nicht mehr eingreifen.

### Einmalig: Zugriff von sirius auf das Image
Auf GitHub unter Settings > Developer settings > Personal access tokens > Tokens (classic) ein
Token **nur** mit `read:packages` erstellen. Dann auf dem Server (Token bei "Password" einfügen):

    ssh sirius
    docker login ghcr.io -u dave-it

## Einmalig / nach DNS
1. DNS: A-Record `devel.ice-cross.at` -> `185.164.5.30`
2. Zertifikat: `sudo certbot --nginx -d devel.ice-cross.at`
3. Erster Staff-Zugang:
   `ssh sirius 'cd ~/kos-events && docker compose exec web bin/rails runner "User.create!(email_address: %q(...), password: %q(...), role: :staff)"'`
4. Mail: `SMTP_ADDRESS/PORT/USERNAME/PASSWORD` in `~/kos-events/.env`, dann `docker compose up -d`.
   Ohne SMTP_PASSWORD werden keine Mails (Einladungen, Passwort-Reset) verschickt.
5. Inhalte: `docker compose exec web bin/rails db:seed` (legt nur Fehlendes an).

## Nützlich
    ssh sirius 'cd ~/kos-events && docker compose logs -f web'
    ssh sirius 'cd ~/kos-events && docker compose exec web bin/rails console'
    ssh sirius 'cd ~/kos-events && docker compose exec db pg_dump -U kos_events kos_events_production' > backup.sql

## Live-Chat (Action Cable)
Der nginx-Eintrag braucht einen eigenen Block für die WebSocket-Verbindung, sonst kommen
neue Nachrichten erst beim Neuladen an:

    location /cable {
        proxy_pass http://127.0.0.1:3012;
        proxy_http_version 1.1;
        proxy_set_header Upgrade $http_upgrade;
        proxy_set_header Connection "upgrade";
        proxy_set_header Host $host;
        proxy_set_header X-Forwarded-Proto $scheme;
        proxy_read_timeout 3600;
    }

Nach dem ersten Deploy mit Chat einmal `bin/rails db:seed` ausführen (legt die Start-Kanäle an).

## Push-Benachrichtigungen
Chat und Ankündigungen kommen als Push aufs Gerät, wenn der Fahrer es in der App unter
"Benachrichtigungen" einschaltet (zusätzlich oder statt E-Mail). Dafür braucht der Server ein
VAPID-Schlüsselpaar in `~/kos-events/.env`. Einmalig auf dem Server erzeugen und direkt in die Datei
schreiben, damit der private Schlüssel nirgends angezeigt wird:

    cd ~/kos-events
    docker compose exec -T web bin/rails push:keys >> .env
    docker compose up -d --no-build

Den Schlüssel danach nicht mehr ändern: Mit einem neuen Schlüssel erreicht der Server bestehende
Geräte nicht mehr, jeder müsste Push neu einschalten. `.env` gehört in den Passwortmanager.

- Geräte stehen in `push_subscriptions` (Team-Bereich: Fahrerliste und Zugänge zeigen Geräte je Konto).
- Gesendet wird im Hintergrund (Solid Queue). Abgelaufene Geräte werden automatisch gelöscht.
- Per E-Mail: Ankündigungen jede, Chat höchstens eine je Kanal und 30 Minuten.
- iPhone und iPad: Push geht nur, wenn die App zum Home-Bildschirm hinzugefügt wurde (iOS 16.4 oder neuer).

## Datensicherung
- Täglich 03:17 UTC per cron (Benutzer `deploy`): `~/kos-events/backup.sh` (Quelle: `deploy/backup.sh`).
- Zusätzlich vor jedem Deploy (`vor-<commit>.sql.gz`).
- Ablage: `~/kos-events/backups/`, Protokoll `backup.log`. Nach 30 Tagen wird gelöscht.
- Neben der Datenbank (`taeglich-*.sql.gz`) wird das Volume `storage` mit den hochgeladenen Dateien (Verzichtserklärungen)
  gesichert: `dateien-*.tar.gz`. Alte Sicherungen werden nur nach einem Lauf gelöscht, bei dem beides geklappt hat.
- Schlägt ein Lauf fehl, liegt dort die Datei `LETZTER-FEHLER`.
- **Die Sicherungen liegen auf demselben Server.** Gegen einen Serverausfall hilft nur eine Kopie anderswo.
  `.env` (mit Master-Key und Datenbank-Passwort) ist nicht enthalten und gehört in den Passwortmanager.

Eintrag in `crontab -e`:

    17 3 * * * /bin/sh /home/deploy/kos-events/backup.sh >/dev/null 2>&1

### Wiederherstellen
Überschreibt den aktuellen Stand, vorher mit `sh backup.sh` sichern. In `~/kos-events` auf dem Server:

    docker compose stop web
    docker compose exec -T db dropdb -U kos_events kos_events_production
    docker compose exec -T db createdb -U kos_events kos_events_production
    gunzip -c backups/<datei>.sql.gz | docker compose exec -T db psql -v ON_ERROR_STOP=1 -q -U kos_events -d kos_events_production
    docker compose start web

Hochgeladene Dateien zurückspielen (ersetzt den Inhalt von `storage`):

    docker compose exec -T web sh -c 'rm -rf /rails/storage/*'
    docker compose exec -T web tar -xzf - -C /rails < backups/dateien-<datum>.tar.gz

## Uploads (Verzichtserklärungen)
- Fahrer laden unterschriebene Waiver als PDF oder Foto hoch (bis 10 MB). Die Dateien liegen im Volume `storage` des Web-Containers
  und werden nur über geprüfte Aktionen ausgeliefert (Fahrer: eigene Datei, Team: alle).
- nginx muss größere Uploads durchlassen: `client_max_body_size 12m;` im Server-Block von ice-cross.at
  (steht in `deploy/nginx/ice-cross.at.conf`), danach `sudo nginx -t && sudo systemctl reload nginx`.
- Aufbewahrung: drei Jahre nach dem Event, dann löscht `DataRetentionJob` die Datei (siehe Datenschutzerklärung).
- Die Formulare (Erwachsene und unter 18, Deutsch und Englisch) werden pro Event im Event-Formular hochgeladen.
