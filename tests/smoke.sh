#!/usr/bin/env bash
# Startet den Modus „server“ ohne Audiogerät in einem leeren Verzeichnis und prüft Seiten,
# Sprachen, Patterns, REST, WebSocket (braucht node) und Zugriffsschutz.
# Aufruf: tests/smoke.sh <binärdatei> [port]
set -u
bin=$(realpath "${1:?Binärdatei fehlt}"); port=${2:-18770}; base=http://127.0.0.1:$port; fail=0
here=$(cd "$(dirname "$0")" && pwd); work=$(mktemp -d); cd "$work" || exit 1
env -i PATH="$PATH" HOME="$work" SDL_AUDIODRIVER=dummy "$bin" --mode=server --port="$port" >log 2>&1 & pid=$!
trap 'kill $pid 2>/dev/null; wait $pid 2>/dev/null; rm -rf "$work"' EXIT
for _ in $(seq 100); do curl -s -o /dev/null "$base/" && break; sleep 0.05; done
kill -0 $pid 2>/dev/null || { echo "FAIL Start"; cat log; exit 1; }

report() { if [ "$1" = 0 ]; then echo "ok   $2"; else echo "FAIL $2"; fail=1; fi; }
check() { # Beschreibung, erwarteter Text, curl-Argumente...
    local name=$1 want=$2; shift 2
    curl -s -m 5 -i "$@" | grep -aqF -- "$want"; report $? "$name"
}
while read -r code help author; do
    check "Hilfe $code" ">$help<"   "$base/help?lang=$code"
    check "Info $code"  ">$author<" "$base/about?lang=$code"
    check "Start $code" "<html lang=\"$code\"" "$base/?lang=$code"
done <<'L'
de Hilfe Autor
en Help Author
ja ヘルプ 作者
fr Aide Auteur
es Ayuda Autor
tr Yardım Yazar
L
check "Accept-Language"    'lang="fr"' -H 'Accept-Language: it, fr;q=0.8' "$base/"
check "Cookie"             'lang="tr"' -H 'Cookie: drummachine_lang=tr' -H 'Accept-Language: fr' "$base/"
check "Unbekannte Sprache" 'lang="en"' "$base/?lang=xx"
check "tabler.io lokal"    '200 OK' "$base/assets/tabler.min.css"
check "htmx lokal"         '200 OK' "$base/assets/htmx.min.js"
curl -s -H 'HX-Request: true' "$base/help" | grep -q '<html'; report $((! $?)) "Hilfe als Fragment"

check "Speichern"          'Gespeichert: ab' -H 'Cookie: drummachine_lang=de' -d 'name=a/b' "$base/patterns"
[ -f data/patterns/ab.pat ]; report $? "Pattern-Datei"
check "Laden"              'Loaded: ab' -d 'name=ab' "$base/patterns/load"
check "Fehlendes Pattern"  '400 Bad Request' -d 'name=nope' "$base/patterns/load"
check "Fehler übersetzt"   'Kalıp bulunamadı: nope' -H 'Cookie: drummachine_lang=tr' -d 'name=nope' "$base/patterns/load"
check "Text übernehmen"    'Grid taken' --data-urlencode $'text=bpm=99\nCrash=x..x' "$base/text"
check "Text anzeigen"      'Crash=x..x............' "$base/text"
check "Löschen"            'Deleted: ab' -d 'name=ab' "$base/patterns/delete"
curl -s "$base/export?name=x" -o x.wav; [ "$(head -c 4 x.wav)" = RIFF ]; report $? "WAV-Download"
check "WAV-Dateiname"      'filename="ab.wav"' "$base/export?name=a%22%0d%0ab"

check "REST Zustand"       '"bpm":99' "$base/api/v1/state"
check "REST speichern"     '"name":"r1"' -X PUT "$base/api/v1/patterns/r1"
check "REST Liste"         '["r1"]' "$base/api/v1/patterns"
check "REST 404"           '404 Not Found' -X POST "$base/api/v1/patterns/nope/load"
check "REST BPM"           '204 No Content' -X PUT -H 'Content-Type: application/json' -d '{"bpm":150}' "$base/api/v1/bpm"
check "REST BPM gesetzt"   '"bpm":150' "$base/api/v1/state"

check "Fremder Host"       '403' -H 'Host: evil.example' "$base/"
check "Fremde Herkunft"    '403' -H 'Origin: http://evil.example' "$base/ws"
check "Fremdes Formular"   '403' -H 'Origin: http://evil.example' -d 'name=x' "$base/patterns"
if command -v node >/dev/null; then node "$here/live_socket.mjs" "$port"; report $? "WebSocket"; fi

kill -TERM $pid; wait $pid; report $? "Sauberes Ende"
grep -q '^volumes=33,' .config/d-drummachine/settings.conf; report $? "Einstellungen beim Ende gespeichert"
exit $fail
