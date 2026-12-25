/// Textformat für Patterns (Dateien, Textfeld, Zwischenablage).
///   bpm=120
///   Kick=x...x...x...x...
///   Snare=....x.......x...
/// Jede Rasterzeile gehört der Reihe nach zu Spur 1, 2, ...; der Schlüssel ist
/// das Instrument dieser Spur. Zeilen mit unbekanntem Schlüssel werden ignoriert.
module uim.drummachine.domain.services.pattern_text;

import std.conv : to;
import std.string : splitLines, indexOf, strip;
import uim.drummachine.domain.types.instruments;
import uim.drummachine.domain.types.limits;
import uim.drummachine.domain.types.pattern_data : PatternData;

string toText(in PatternData d) @safe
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

PatternData fromText(string text) @safe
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
    d.bpm = clampBpm(d.bpm);
    return d;
}
