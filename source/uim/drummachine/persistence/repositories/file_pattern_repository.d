/// Patterns als .pat-Textdateien in einem Verzeichnis.
module uim.drummachine.persistence.repositories.file_pattern_repository;

static import std.file;
import std.algorithm : sort;
import std.path : baseName, buildPath, stripExtension;
import uim.drummachine.domain.entities.stored_pattern : StoredPattern;
import uim.drummachine.domain.services.pattern_text : fromText, toText;
import uim.drummachine.persistence.storages.atomic_file : replaceFile;
import uim.drummachine.ports.repositories.pattern_repository : IPatternRepository;

final class FilePatternRepository : IPatternRepository
{
    private string directory;

    this(string directory) { this.directory = directory; }

@safe:

    string[] names()
    {
        if (!std.file.exists(directory))
            return [];
        string[] result;
        () @trusted {
            foreach (e; std.file.dirEntries(directory, "*.pat", std.file.SpanMode.shallow))
                result ~= baseName(e.name).stripExtension;
        }();
        result.sort();
        return result;
    }

    bool exists(string name) { return std.file.exists(path(name)); }

    StoredPattern getById(string name)
    {
        return StoredPattern(name, fromText(std.file.readText(path(name))));
    }

    void save(StoredPattern p) { replaceFile(path(p.name), toText(p.data)); }

    void remove(StoredPattern p) { std.file.remove(path(p.name)); }

    private string path(string name) const { return buildPath(directory, name ~ ".pat"); }
}
