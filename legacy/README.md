# Drum Machine (D, GtkD, SDL2)

16 Steps · 8 Spuren · 16 Instrumente · MIDI-Steuerung · Pattern speichern/laden · Text-Ein-/Ausgabe · WAV-Export

## Architektur (Clean / Hexagonal)

```
 ┌──────────────── adapters/inbound ───────────────┐
 │  gtk_view.d  (GUI, GtkD / GTK 3)                │
 │  alsa_midi_input.d  (MIDI-Eingang, ALSA)        │
 │  i18n.d  (Texte: Englisch / Deutsch)            │
 └───────────────────────┬─────────────────────────┘
                         ▼
 ┌──────────────────── application ────────────────┐
 │  drum_machine_service.d   (Use Cases)           │
 │  ports.d                  (IPatternRepository,  │
 │                            IAudioOutput,        │
 │                            IWavExporter,        │
 │                            IMidiInput,          │
 │                            ISettingsStore)      │
 │  settings.d               (Einstellungen)       │
 │  pattern_text.d, errors.d                       │
 └───────────────────────┬─────────────────────────┘
                         ▼
 ┌────────────────────── domain ───────────────────┐
 │  model.d  synth.d  sequencer.d                  │
 └─────────────────────────────────────────────────┘
                         ▲ implementiert Ports
 ┌─────────────── adapters/outbound ───────────────┐
 │  sdl_audio_output.d  file_pattern_repository.d  │
 │  file_wav_exporter.d  file_settings_store.d     │
 └─────────────────────────────────────────────────┘
 app.d = Composition Root (verdrahtet alles)
```

Abhängigkeitsregel: `adapters → application → domain`. Die Domäne kennt weder GUI noch SDL noch Dateisystem.

## Starten

    sudo apt install libsdl2-dev libgtk-3-dev
    dub run

## Tests (ohne GUI/SDL, mit Fake-Adaptern)

    dub test

## Instrumente

Jede Spur hat eine Auswahlliste (links neben dem Raster). Beim Wechseln ist das Instrument
sofort einmal zu hören. Dieselbe Klangfarbe darf auf mehreren Spuren liegen.

Kick, Snare, Hi-Hat, Clap, Open-Hat, Tom, Rim, Cowbell, Kick-808, Snare-Tight,
Tom-Hi, Tom-Lo, Clave, Shaker, Crash, Conga

## MIDI

Die App meldet sich als ALSA-Sequencer-Client **„D Drum Machine:MIDI In“** an und verbindet
sich beim Start automatisch mit allen angeschlossenen Hardware-Geräten. Weitere Quellen lassen
sich in der MIDI-Leiste auswählen und verbinden (↻ liest neu angesteckte Geräte ein) oder per
`aconnect <quelle> "D Drum Machine"`. libasound wird zur Laufzeit geladen; fehlt sie, läuft
die App ohne MIDI.

| MIDI                         | Wirkung                                            |
|------------------------------|----------------------------------------------------|
| Note Basisnote … +7 (Std. 36–43, C1–G1) | spielt Spur 1–8 an, mit Anschlagstärke |
| CC 70–77                     | Lautstärke Spur 1–8                                |
| Start / Continue / Stop      | Transport                                          |

Alle Kanäle werden angenommen. Mit **● Aufnahme** + Play landen gespielte Noten,
auf den nächsten 16tel-Step quantisiert, im Raster.

## Sprache & Einstellungen

Die Oberfläche ist standardmäßig **Englisch**; **Deutsch** lässt sich oben rechts unter
*Language/Sprache* wählen (wirkt sofort, ohne Neustart).

Einstellungen werden lokal gespeichert in
`$XDG_CONFIG_HOME/d-drummachine/settings.conf` (meist `~/.config/d-drummachine/settings.conf`):
Sprache, MIDI-Basisnote, Lautstärken, Mute, Fenstergröße, letzter Pattern-Name.
Gespeichert wird beim Sprachwechsel, bei Änderung der Basisnote, beim Speichern/Laden eines
Patterns und beim Schließen des Fensters. Fehlt die Datei oder ist ein Wert ungültig,
gelten die Standardwerte. Zum Zurücksetzen die Datei löschen.

## Bedienung & Tastenkürzel

Raster per Mausklick oder Tastatur (`Tab`/Pfeiltasten zum Feld, `Leertaste` schaltet um).
Ausführliche Hilfe in der App: Knopf **Hilfe** oder `F1`.

| Taste            | Wirkung                       |
|------------------|-------------------------------|
| `F1`             | Hilfe                         |
| `Strg+Leertaste` | Play / Stop                   |
| `Strg+R`         | Aufnahme an/aus               |
| `Strg+S`         | Pattern speichern             |
| `Alt+1 … Alt+8`  | Spur 1–8 live anspielen       |

## Pattern-Format (`patterns/<name>.pat`)

    bpm=120
    Kick=x...x...x...x...
    Snare=....x.......x...

Die Rasterzeilen gehören der Reihe nach zu Spur 1–8; der Schlüssel ist das Instrument der Spur
(z. B. `Kick-808=x...`). Ältere Dateien bleiben lesbar.
