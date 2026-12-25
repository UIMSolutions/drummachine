/// Lokal gespeicherte Benutzereinstellungen.
module uim.drummachine.application.dtos.settings;

import uim.drummachine.domain.entities.mixer : defaultVolumes;
import uim.drummachine.domain.types.limits : TRACKS;

enum DEFAULT_MIDI_BASE_NOTE = 36;
enum MAX_MIDI_BASE_NOTE = 120; /// Basisnote + 7 muss noch eine MIDI-Note (0..127) sein.

struct Settings
{
    string language; /// leer = noch nicht gewählt
    int midiBaseNote = DEFAULT_MIDI_BASE_NOTE;
    int[TRACKS] volumes = defaultVolumes;
    bool[TRACKS] muted;
    int windowWidth = 1250;
    int windowHeight = 900;
    string lastPattern = "pattern1";
}

/// Unsinnige Fenstergrößen (z. B. minimiert) werden nicht übernommen.
bool isUsableWindowSize(int v) pure nothrow @nogc @safe
{
    return v >= 300 && v <= 10_000;
}
