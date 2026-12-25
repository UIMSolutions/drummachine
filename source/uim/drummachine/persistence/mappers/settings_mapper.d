/// Wandelt Einstellungen in Text (key=value) und zurück.
module uim.drummachine.persistence.mappers.settings_mapper;

import std.conv : ConvException, to;
import std.string : indexOf, split, splitLines, strip;
import uim.drummachine.application.dtos.settings;
import uim.drummachine.domain.enumerations.language;
import uim.drummachine.domain.types.limits : TRACKS;

string formatSettings(in Settings s)
{
    string o = "# D Drum Machine settings\n";
    o ~= "language=" ~ s.language ~ "\n";
    o ~= "midiBaseNote=" ~ s.midiBaseNote.to!string ~ "\n";
    o ~= "volumes=" ~ joinInts(s.volumes[]) ~ "\n";
    int[TRACKS] m;
    foreach (t; 0 .. TRACKS)
        m[t] = s.muted[t] ? 1 : 0;
    o ~= "muted=" ~ joinInts(m[]) ~ "\n";
    o ~= "windowWidth=" ~ s.windowWidth.to!string ~ "\n";
    o ~= "windowHeight=" ~ s.windowHeight.to!string ~ "\n";
    o ~= "lastPattern=" ~ s.lastPattern ~ "\n";
    return o;
}

/// Liest Einstellungen; unbekannte Schlüssel und ungültige Werte werden ignoriert
/// (dann gilt der Standardwert).
Settings parseSettings(string text)
{
    Settings s;
    foreach (line; text.splitLines)
    {
        auto p = line.indexOf('=');
        if (line.strip.length == 0 || line.strip[0] == '#' || p < 0)
            continue;
        auto key = line[0 .. p].strip;
        auto val = line[p + 1 .. $].strip;
        try
        {
            switch (key)
            {
            case "language":
                Language language;
                if (tryParseLanguage(val, language))
                    s.language = language;
                break;
            case "midiBaseNote":
                immutable n = val.to!int;
                if (n >= 0 && n <= MAX_MIDI_BASE_NOTE)
                    s.midiBaseNote = n;
                break;
            case "volumes":
                auto parts = val.split(',');
                foreach (t; 0 .. TRACKS)
                    if (t < parts.length)
                    {
                        immutable v = parts[t].strip.to!int;
                        if (v >= 0 && v <= 100)
                            s.volumes[t] = v;
                    }
                break;
            case "muted":
                auto parts = val.split(',');
                foreach (t; 0 .. TRACKS)
                    if (t < parts.length)
                        s.muted[t] = parts[t].strip == "1";
                break;
            case "windowWidth":
                s.windowWidth = windowSize(val.to!int, s.windowWidth);
                break;
            case "windowHeight":
                s.windowHeight = windowSize(val.to!int, s.windowHeight);
                break;
            case "lastPattern":
                s.lastPattern = val;
                break;
            default:
                break;
            }
        }
        catch (ConvException)
        {
        }
    }
    return s;
}

private int windowSize(int v, int fallback)
{
    return isUsableWindowSize(v) ? v : fallback;
}

private string joinInts(const int[] xs)
{
    string o;
    foreach (i, x; xs)
        o ~= (i ? "," : "") ~ x.to!string;
    return o;
}
