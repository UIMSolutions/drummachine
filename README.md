# D Drum Machine

16 Steps · 8 Spuren · 16 Instrumente · MIDI-Steuerung · Patterns speichern und laden · Text-Ein-/Ausgabe · WAV-Export

In D mit vibe.d. Die Oberfläche (tabler.io, htmx) erscheint im eigenen Fenster oder im Browser,
der Ton läuft über SDL2 auf dem Rechner, auf dem das Programm läuft.

Autor: Ozan Nurettin Süel · Lizenz: MIT

## Voraussetzungen
- dub mit dmd oder ldc, OpenSSL
- SDL2: `sudo apt install libsdl2-2.0-0`
- nur für den Modus `desktop`: [libwebview](https://github.com/webview/webview) mit WebKitGTK

Zur Laufzeit ist kein Internet nötig: tabler.io, htmx und alle Texte stecken in der Programmdatei.

## Starten
    dub run                             # Modus desktop: eigenes Fenster (webview)
    dub run -- --mode=server            # Modus server: http://127.0.0.1:8770 im Browser öffnen
    dub run -c server                   # nur Modus server, baut ohne libwebview
    dub run -- --mode=server --port=9000 --lang=ja
    dub run -- --help                   # Hilfe
    dub run -- --version                # Version, Autor, Lizenz

| | Desktop | Server |
|---|---|---|
| Oberfläche | eigenes Fenster | beliebig viele Browser, alle bedienen dieselbe Drum Machine |
| Adresse | 127.0.0.1, freier Port | `bindAddress` und `port` |
| Sprache gemerkt in | Einstellungsdatei | Cookie |
| WAV-Export | Datei im Pattern-Ordner | Download |
| Ende | Fenster schließen | Strg+C |

## Sprachen
Deutsch, Englisch, Japanisch, Französisch, Spanisch, Türkisch. Es gilt der Reihe nach: Auswahl in der
Oberfläche oder `--lang`, gemerkte Auswahl, Konfiguration, Sprache des Browsers oder Systems, Englisch.

Die Texte liegen in `data/i18n/<code>.json`. Liegt das Verzeichnis beim Start im Arbeitsverzeichnis, haben die
Dateien Vorrang vor den eingebetteten Texten. Neue Sprache: Datei anlegen und `Language` in
`source/uim/drummachine/domain/enumerations/language.d` ergänzen.

## Bedienung
Ausführlich in der Oberfläche unter **Hilfe** (`F1`); Version und Lizenzen unter **Info**.

| Taste | Wirkung |
|---|---|
| `F1` | Hilfe |
| `Strg+Leertaste` | Play / Stop |
| `Strg+R` | Aufnahme an/aus |
| `Strg+S` | Pattern speichern |
| `Alt+1 … Alt+8` | Spur 1–8 live anspielen |
| Pfeiltasten, `Leertaste` | im Raster bewegen, Feld umschalten |

## MIDI
Die App meldet sich als ALSA-Port **„D Drum Machine:MIDI In“** an und verbindet sich beim Start mit allen
angeschlossenen Geräten. libasound wird zur Laufzeit geladen; fehlt sie, läuft die App ohne MIDI.

| MIDI | Wirkung |
|---|---|
| Basisnote … +7 (Vorgabe 36–43) | spielt Spur 1–8 mit Anschlagstärke |
| CC 70–77 | Lautstärke Spur 1–8 |
| Start / Continue / Stop | Wiedergabe |

## Konfiguration
Vorrang: eingebettete Vorgaben < `config/default.yaml` < Umgebungsvariablen < Kommandozeile.

| Schlüssel | Umgebungsvariable | Vorgabe |
|---|---|---|
| `mode` | `DRUMMACHINE_MODE` | `auto` |
| `bindAddress` | `DRUMMACHINE_BIND_ADDRESS` | `127.0.0.1` |
| `port` | `DRUMMACHINE_PORT` | `8770` |
| `allowedHosts` | `DRUMMACHINE_ALLOWED_HOSTS` | leer |
| `tlsCertificate`, `tlsKey` | `DRUMMACHINE_TLS_CERTIFICATE`, `DRUMMACHINE_TLS_KEY` | leer (kein HTTPS) |
| `language` | `DRUMMACHINE_LANGUAGE` | `auto` |
| `logLevel` | `DRUMMACHINE_LOG_LEVEL` | `info` |
| `storage` | `DRUMMACHINE_STORAGE` | `filesystem` (oder `memory`) |
| `patternsDir` | `DRUMMACHINE_PATTERNS_DIR` | `data/patterns` |
| `settingsFile` | `DRUMMACHINE_SETTINGS_FILE` | leer = `~/.config/d-drummachine/settings.conf` |
| `translationsDir` | `DRUMMACHINE_TRANSLATIONS_DIR` | `data/i18n` |

Relative Pfade gelten ab dem Arbeitsverzeichnis.

### Von anderen Rechnern bedienen
**Es gibt keine Anmeldung.** Nur in einem vertrauenswürdigen Netz verwenden:

    DRUMMACHINE_ALLOWED_HOSTS=192.168.1.20 dub run -c server -- --bind=0.0.0.0

`allowedHosts` nennt die Namen oder Adressen, unter denen die Browser den Rechner aufrufen.
Andere Namen und Anfragen fremder Webseiten weist der Server ab.

## REST
| Aufruf | Wirkung |
|---|---|
| `GET /api/v1/state` | Zustand (Tempo, Spuren, laufender Step) |
| `GET /api/v1/instruments` | Namen der Instrumente |
| `POST /api/v1/play`, `POST /api/v1/stop` | Wiedergabe |
| `PUT /api/v1/bpm` mit `{"bpm": 120}` | Tempo |
| `GET`, `PUT /api/v1/grid` (`{"text": "..."}`) | Raster im Textformat |
| `GET /api/v1/patterns` | Namen der Patterns |
| `PUT`, `DELETE /api/v1/patterns/<name>` | Raster speichern, Pattern löschen |
| `POST /api/v1/patterns/<name>/load` | Pattern laden |

## Pattern-Format (`data/patterns/<name>.pat`)
    bpm=120
    Kick=x...x...x...x...
    Snare=....x.......x...

Die Zeilen gehören der Reihe nach zu Spur 1–8; der Schlüssel ist das Instrument der Spur.

## Architektur
Hexagonal unter `source/uim/drummachine/`; Abhängigkeiten zeigen nach innen.

| Schicht | Inhalt |
|---|---|
| `domain` | Pattern, Mixer, Sequencer, Klangsynthese, Textformat, Sprachen, Fehler |
| `ports` | Steuerung, Übersetzer, Audio, MIDI, Ablagen |
| `application` | Use Cases `ControlDrumMachine`, `TranslationService`, WAV-Kodierung, DTOs |
| `infrastructure` | Konfiguration, Logging, SDL-Audio, ALSA-MIDI |
| `persistence` | Patterns (Dateien, Speicher), Einstellungen, Übersetzungen, WAV-Dateien |
| `presentation` | `cli`, `http` (Server, Zugriffsschutz), `web` (Diet, htmx, WebSocket), `rest`, `webview` |

`source/app.d` verdrahtet alles. Diagramme: [docs/uml.md](docs/uml.md), NAF: [docs/naf.md](docs/naf.md).
Die frühere GTK-Fassung liegt in `legacy/`; sie wird nicht mehr gebaut.

## Tests
    dub test -c server                                              # Unit-Tests, ohne Ton und MIDI
    dub build -c server && tests/smoke.sh build/drummachine-server  # Server über HTTP und WebSocket
