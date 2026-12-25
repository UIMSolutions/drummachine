/// Übersetzungen aus data/i18n, beim Kompilieren in die Binärdatei eingebettet.
module uim.drummachine.persistence.repositories.embedded_translation_repository;

import std.traits : EnumMembers;
import uim.drummachine.domain.enumerations.language : Language;
import uim.drummachine.persistence.mappers.translation_mapper : toCatalog;
import uim.drummachine.ports.repositories.translation_repository : ITranslationRepository;

final class EmbeddedTranslationRepository : ITranslationRepository
{
    string[string] load(Language language)
    {
        final switch (language)
        {
            static foreach (l; EnumMembers!Language)
            {
        case l:
                return toCatalog(l, import("i18n/" ~ l ~ ".json"));
            }
        }
    }
}
