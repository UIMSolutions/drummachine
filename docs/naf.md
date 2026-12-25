# NAF-v4-Beschreibung

| Sicht | Inhalt |
|---|---|
| C1 Fähigkeiten | Rhythmen programmieren, live spielen und aufnehmen, speichern und exportieren; Bedienung in sechs Sprachen; Betrieb ohne Internet |
| C2 Ziel | Drum Machine für einen Rechner, wahlweise im Fenster oder über Browser im vertrauenswürdigen Netz |
| S1 Dienste | Oberfläche (`/`), Hilfe (`/help`), Info (`/about`), Live-Steuerung (`/ws`), REST (`/api/v1`) |
| S3 Schnittstellen | HTTP(S), WebSocket mit JSON, ALSA-Sequencer (MIDI), Kommandozeile |
| L1 Knoten | Browser oder webview, Anwendung, Audiogerät, MIDI-Geräte |
| L4 Aktivitäten | Eingabe, Prüfung im Use Case, Domäne, Audio-Rendering (44,1 kHz, 512 Samples je Puffer) |
| L7 Informationen | Patterns, Mixer, Einstellungen, Übersetzungen, Konfiguration |
| P1 Ressourcen | D, vibe.d 0.10.7, uim-foundation, uim-framework, uim-domains, tabler.io 1.0.0, htmx 2.0.11, SDL2, libasound, libwebview |
| P2 Aufbau | Ein Prozess: Server-, Audio- und MIDI-Thread; im Modus `desktop` zusätzlich das Fenster im Haupt-Thread |
| A1 Metadaten | Version 2.0.0, Autor Ozan Nurettin Süel, Lizenz MIT |

## Sicherheit
- Vorgabe ist 127.0.0.1; es gibt keine Anmeldung.
- Host- und Origin-Header werden geprüft, eine Content-Security-Policy ist gesetzt, HTTPS ist möglich.
- Pattern-Namen werden auf Buchstaben, Ziffern, `-` und `_` beschränkt und können keine Pfade sein.

## WebSocket-Nachrichten
| `t` (an den Server) | Felder |
|---|---|
| `play`, `stop` | – |
| `record` | `on` |
| `bpm`, `baseNote` | `value` |
| `step` | `track`, `step`, `on` |
| `instrument`, `volume` | `track`, `value` |
| `mute` | `track`, `on` |
| `trigger` | `track` |
| `window` | `width`, `height` (nur Modus `desktop`) |

Der Server meldet `step` bei jedem neuen Step und `state` bei jeder Änderung. Spuren und Steps zählen ab 0.
Ungültige Nachrichten werden verworfen und protokolliert.
