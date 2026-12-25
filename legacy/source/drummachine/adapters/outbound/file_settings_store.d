/// Outbound-Adapter: Einstellungen als Textdatei (key=value) im Benutzer-Konfigurationsordner,
/// standardmäßig `$XDG_CONFIG_HOME/d-drummachine/settings.conf` bzw. `~/.config/...`.
module drummachine.adapters.outbound.file_settings_store;

static import std.file;
import std.process : environment;
import std.path : buildPath, dirName, expandTilde;
import std.conv : to;
import std.string : splitLines, indexOf, strip, split;
import std.algorithm : canFind;
import drummachine.domain.model : TRACKS;
import drummachine.application.ports : ISettingsStore;
import drummachine.application.settings;

final class FileSettingsStore : ISettingsStore
{
    private string path;

    /// `path` leer: Standardort im Konfigurationsordner des Benutzers.
    this(string path = "")
    {
        this.path = path.length ? path : defaultPath();
    }

    static string defaultPath()
    {
        auto base = environment.get("XDG_CONFIG_HOME", "");
        if (base.length == 0)
            base = expandTilde("~/.config");
        return buildPath(base, "d-drummachine", "settings.conf");
    }

    string location() const { return path; }

    Settings load()
    {
        if (!std.file.exists(path))
            return Settings.init;
        return parseSettings(std.file.readText(path));
    }

    void save(in Settings s)
    {
        std.file.mkdirRecurse(dirName(path));
        // erst in eine temporäre Datei schreiben, dann umbenennen (nie halb geschrieben)
        auto tmp = path ~ ".tmp";
        std.file.write(tmp, formatSettings(s));
        std.file.rename(tmp, path);
    }
}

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
                if (supportedLanguages.canFind(val))
                    s.language = val;
                break;
            case "midiBaseNote":
                immutable n = val.to!int;
                if (n >= 0 && n <= 120)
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
                s.windowWidth = clampSize(val.to!int, s.windowWidth);
                break;
            case "windowHeight":
                s.windowHeight = clampSize(val.to!int, s.windowHeight);
                break;
            case "lastPattern":
                s.lastPattern = val;
                break;
            default:
                break;
            }
        }
        catch (Exception)
        {
        }
    }
    return s;
}

private int clampSize(int v, int fallback)
{
    return (v >= 300 && v <= 10_000) ? v : fallback;
}

private string joinInts(const int[] xs)
{
    string o;
    foreach (i, x; xs)
        o ~= (i ? "," : "") ~ x.to!string;
    return o;
}

unittest // Rundreise
{
    Settings s;
    s.language = "de";
    s.midiBaseNote = 48;
    s.volumes[7] = 5;
    s.muted[1] = true;
    s.windowWidth = 1400;
    s.lastPattern = "groove_2";
    assert(parseSettings(formatSettings(s)) == s);
}

unittest // kaputte oder unbekannte Werte → Standardwerte
{
    auto s = parseSettings("language=klingon\nmidiBaseNote=abc\nvolumes=1,x,500\nfoo=bar\nwindowWidth=5");
    assert(s.language == DEFAULT_LANGUAGE);
    assert(s.midiBaseNote == Settings.init.midiBaseNote);
    assert(s.volumes[0] == 1 && s.volumes[1] == Settings.init.volumes[1]
            && s.volumes[2] == Settings.init.volumes[2]);
    assert(s.windowWidth == Settings.init.windowWidth);
}

unittest // Datei schreiben und lesen
{
    import std.path : buildPath;

    auto dir = buildPath(std.file.tempDir, "drummachine-settings-test");
    scope (exit)
        if (std.file.exists(dir))
            std.file.rmdirRecurse(dir);
    auto store = new FileSettingsStore(buildPath(dir, "sub", "settings.conf"));
    assert(store.load() == Settings.init); // noch keine Datei
    Settings s;
    s.language = "de";
    store.save(s);
    assert(store.load().language == "de");
}
