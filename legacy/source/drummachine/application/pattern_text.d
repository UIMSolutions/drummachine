/// Application: Textformat für Patterns (Dateien, Textfeld, Zwischenablage).
///   bpm=120
///   Kick=x...x...x...x...
///   Snare=....x.......x...
/// Jede Rasterzeile gehört der Reihe nach zu Spur 1, 2, ...; der Schlüssel ist
/// das Instrument dieser Spur. Zeilen mit unbekanntem Schlüssel werden ignoriert.
module drummachine.application.pattern_text;

import std.conv : to;
import std.string : splitLines, indexOf, strip;
import drummachine.domain.model;

string toText(in PatternData d)
{
    string s = "bpm=" ~ d.bpm.to!string ~ "\n";
    foreach (t; 0 .. TRACKS)
    {
        s ~= instrumentNames[d.instruments[t]] ~ "=";
        foreach (st; 0 .. STEPS)
            s ~= d.cells[t][st] ? 'x' : '.';
        s ~= "\n";
    }
    return s;
}

PatternData fromText(string text)
{
    PatternData d;
    int track = 0;
    foreach (line; text.splitLines)
    {
        auto p = line.indexOf('=');
        if (p < 0)
            continue;
        auto key = line[0 .. p].strip;
        auto val = line[p + 1 .. $].strip;
        if (key == "bpm")
        {
            try
                d.bpm = val.to!int;
            catch (Exception)
            {
            }
            continue;
        }
        immutable inst = instrumentIndex(key);
        if (inst < 0 || track >= TRACKS)
            continue;
        d.instruments[track] = inst;
        foreach (i, c; val)
            if (i < STEPS)
                d.cells[track][i] = (c == 'x' || c == 'X');
        track++;
    }
    if (d.bpm < MIN_BPM)
        d.bpm = MIN_BPM;
    if (d.bpm > MAX_BPM)
        d.bpm = MAX_BPM;
    return d;
}

unittest // Rundreise mit getauschten Instrumenten
{
    PatternData d;
    d.bpm = 99;
    d.instruments[0] = instrumentIndex("Kick-808");
    d.instruments[3] = instrumentIndex("Kick-808"); // doppelt erlaubt
    d.cells[3][5] = true;
    auto back = fromText(toText(d));
    assert(back == d);
}

unittest // altes Format bleibt lesbar
{
    auto d = fromText("bpm=130\nKick=x...\nSnare=....x\n");
    assert(d.bpm == 130);
    assert(d.instruments == defaultInstruments);
    assert(d.cells[0][0] && d.cells[1][4]);
}
