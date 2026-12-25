/// Verfügbare Instrumente (Klangfarben). Jede Spur spielt genau eines davon.
module uim.drummachine.domain.types.instruments;

import uim.drummachine.domain.types.limits : TRACKS;

/// Die ersten acht entsprechen der Standardbelegung der Spuren.
/// Die Reihenfolge gehört zur Klangsynthese in `domain.services.synth`.
immutable string[] instrumentNames = [
    "Kick", "Snare", "Hi-Hat", "Clap", "Open-Hat", "Tom", "Rim", "Cowbell",
    "Kick-808", "Snare-Tight", "Tom-Hi", "Tom-Lo", "Clave", "Shaker", "Crash", "Conga"
];

enum INSTRUMENTS = cast(int) instrumentNames.length;

/// Standardbelegung: Spur i spielt Instrument i.
immutable int[TRACKS] defaultInstruments = [0, 1, 2, 3, 4, 5, 6, 7];

/// Index eines Instruments anhand seines Namens (Groß-/Kleinschreibung egal), sonst -1.
int instrumentIndex(string name) pure @safe
{
    import std.uni : icmp;

    foreach (i, n; instrumentNames)
        if (icmp(n, name) == 0)
            return cast(int) i;
    return -1;
}
