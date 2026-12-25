/// Domäne: Grundbegriffe der Drum Machine. Keine Abhängigkeit nach außen.
module drummachine.domain.model;

import core.atomic;

enum TRACKS = 8;
enum STEPS = 16;
enum SAMPLE_RATE = 44100;
enum MIN_BPM = 60;
enum MAX_BPM = 200;
enum DEFAULT_BPM = 120;

/// Verfügbare Instrumente (Klangfarben). Jede Spur spielt genau eines davon.
/// Die ersten acht entsprechen der ursprünglichen Spurbelegung.
immutable string[] instrumentNames = [
    "Kick", "Snare", "Hi-Hat", "Clap", "Open-Hat", "Tom", "Rim", "Cowbell",
    "Kick-808", "Snare-Tight", "Tom-Hi", "Tom-Lo", "Clave", "Shaker", "Crash", "Conga"
];

enum INSTRUMENTS = cast(int) instrumentNames.length;

/// Standardbelegung: Spur i spielt Instrument i.
immutable int[TRACKS] defaultInstruments = [0, 1, 2, 3, 4, 5, 6, 7];

/// Index eines Instruments anhand seines Namens (Groß-/Kleinschreibung egal), sonst -1.
int instrumentIndex(string name) pure
{
    import std.uni : icmp;

    foreach (i, n; instrumentNames)
        if (icmp(n, name) == 0)
            return cast(int) i;
    return -1;
}

/// Wertetyp: Momentaufnahme eines Patterns (zum Speichern/Laden/Austauschen).
struct PatternData
{
    int bpm = DEFAULT_BPM;
    int[TRACKS] instruments = defaultInstruments;
    bool[STEPS][TRACKS] cells;
}

/// Standard-Beat: Kick auf 1/5/9/13, Snare auf 5/13, Hi-Hat auf jedem zweiten Step.
PatternData defaultBeat()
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

/// Step-Raster plus Instrumentbelegung der Spuren
/// (thread-sicher: GUI-/MIDI-Thread schreiben, Audio-Thread liest).
final class Pattern
{
    private shared int[STEPS][TRACKS] cells;
    private shared int[TRACKS] instr = defaultInstruments;

    int instrument(int track) nothrow @nogc
    {
        return atomicLoad(instr[track]);
    }

    void setInstrument(int track, int instrument) nothrow @nogc
    {
        if (instrument >= 0 && instrument < INSTRUMENTS)
            atomicStore(instr[track], instrument);
    }

    bool isSet(int track, int step) nothrow @nogc
    {
        return atomicLoad(cells[track][step]) != 0;
    }

    void set(int track, int step, bool on) nothrow @nogc
    {
        atomicStore(cells[track][step], on ? 1 : 0);
    }

    void clear() nothrow @nogc
    {
        foreach (t; 0 .. TRACKS)
            foreach (s; 0 .. STEPS)
                atomicStore(cells[t][s], 0);
    }
}

/// Standard-Lautstärken (0..100) der Spuren.
immutable int[TRACKS] defaultVolumes = [80, 80, 60, 70, 60, 70, 60, 50];

/// Lautstärke (0..100) und Mute pro Spur (thread-sicher).
final class Mixer
{
    private shared int[TRACKS] vol = defaultVolumes;
    private shared int[TRACKS] muted;

    int volume(int track) nothrow @nogc
    {
        return atomicLoad(vol[track]);
    }

    void setVolume(int track, int v) nothrow @nogc
    {
        atomicStore(vol[track], v < 0 ? 0 : (v > 100 ? 100 : v));
    }

    bool isMuted(int track) nothrow @nogc
    {
        return atomicLoad(muted[track]) != 0;
    }

    void setMuted(int track, bool m) nothrow @nogc
    {
        atomicStore(muted[track], m ? 1 : 0);
    }

    /// Verstärkungsfaktor 0..1 (0 bei Mute)
    float gain(int track) nothrow @nogc
    {
        return isMuted(track) ? 0.0f : volume(track) / 100.0f;
    }
}
