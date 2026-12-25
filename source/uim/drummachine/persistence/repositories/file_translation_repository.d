/// Übersetzungen aus einem Verzeichnis: Texte anpassen, ohne neu zu kompilieren.
module uim.drummachine.persistence.repositories.file_translation_repository;

import std.file : exists, readText;
import std.path : buildPath;
import uim.drummachine.domain.enumerations.language : Language;
import uim.drummachine.persistence.mappers.translation_mapper : toCatalog;
import uim.drummachine.ports.repositories.translation_repository : ITranslationRepository;

final class FileTranslationRepository : ITranslationRepository
{
    private string directory;

    this(string directory) { this.directory = directory; }

    string[string] load(Language language)
    {
        immutable path = buildPath(directory, language ~ ".json");
        return directory.length && path.exists ? toCatalog(language, path.readText) : null;
    }
}
