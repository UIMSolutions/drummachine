/// Step-Raster plus Instrumentbelegung der Spuren.
/// Thread-sicher: Server- und MIDI-Thread schreiben, der Audio-Thread liest.
module uim.drummachine.domain.entities.pattern;

import core.atomic : atomicLoad, atomicStore;
import uim.drummachine.domain.types.instruments : defaultInstruments, INSTRUMENTS;
import uim.drummachine.domain.types.limits : STEPS, TRACKS;

final class Pattern
{
    private shared int[STEPS][TRACKS] cells;
    private shared int[TRACKS] instr = defaultInstruments;

nothrow @nogc:

    int instrument(int track) { return atomicLoad(instr[track]); }

    void setInstrument(int track, int instrument)
    {
        if (instrument >= 0 && instrument < INSTRUMENTS)
            atomicStore(instr[track], instrument);
    }

    bool isSet(int track, int step) { return atomicLoad(cells[track][step]) != 0; }

    void set(int track, int step, bool on) { atomicStore(cells[track][step], on ? 1 : 0); }

    void clear()
    {
        foreach (t; 0 .. TRACKS)
            foreach (s; 0 .. STEPS)
                set(t, s, false);
    }
}
