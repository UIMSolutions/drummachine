/// Outbound-Adapter: Patterns als .pat-Textdateien in einem Verzeichnis.
module drummachine.adapters.outbound.file_pattern_repository;

static import std.file;
import std.path : buildPath, baseName, stripExtension;
import std.algorithm : sort;
import drummachine.domain.model : PatternData;
import drummachine.application.ports;
import drummachine.application.pattern_text;

final class FilePatternRepository : IPatternRepository
{
    private string dir;

    this(string dir = "patterns")
    {
        this.dir = dir;
    }

    string[] list()
    {
        if (!std.file.exists(dir))
            return [];
        string[] names;
        foreach (e; std.file.dirEntries(dir, "*.pat", std.file.SpanMode.shallow))
            names ~= baseName(e.name).stripExtension;
        names.sort();
        return names;
    }

    bool exists(string name)
    {
        return std.file.exists(path(name));
    }

    PatternData load(string name)
    {
        return fromText(std.file.readText(path(name)));
    }

    void save(string name, in PatternData data)
    {
        std.file.mkdirRecurse(dir);
        std.file.write(path(name), toText(data));
    }

    void remove(string name)
    {
        std.file.remove(path(name));
    }

    private string path(string name)
    {
        return buildPath(dir, name ~ ".pat");
    }
}
