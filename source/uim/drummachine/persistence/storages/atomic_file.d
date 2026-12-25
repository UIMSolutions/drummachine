/// Dateien so schreiben, dass sie nie halb geschrieben zurückbleiben.
module uim.drummachine.persistence.storages.atomic_file;

static import std.file;
import std.path : dirName;

/// Legt fehlende Verzeichnisse an, schreibt in eine temporäre Datei und benennt sie um.
void replaceFile(string path, const(void)[] content) @safe
{
    std.file.mkdirRecurse(dirName(path));
    immutable tmp = path ~ ".tmp";
    std.file.write(tmp, content);
    std.file.rename(tmp, path);
}
