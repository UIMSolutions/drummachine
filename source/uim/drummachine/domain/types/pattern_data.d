/// Wertetyp: Momentaufnahme eines Patterns (zum Speichern, Laden und Austauschen).
module uim.drummachine.domain.types.pattern_data;

import uim.drummachine.domain.types.instruments : defaultInstruments;
import uim.drummachine.domain.types.limits;

struct PatternData
{
    int bpm = DEFAULT_BPM;
    int[TRACKS] instruments = defaultInstruments;
    bool[STEPS][TRACKS] cells;
}

/// Standard-Beat: Kick auf 1/5/9/13, Snare auf 5/13, Hi-Hat auf jedem zweiten Step.
PatternData defaultBeat() pure nothrow @nogc @safe
{
    PatternData d;
    foreach (s; 0 .. STEPS)
    {
        d.cells[0][s] = (s % 4 == 0);
        d.cells[2][s] = (s % 2 == 0);
    }
    d.cells[1][4] = true;
    d.cells[1][12] = true;
    return d;
}
