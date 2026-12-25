/// Hält alle Texte im Speicher. Spätere Quellen überschreiben frühere.
/// Nach dem Konstruktor unveränderlich, daher ohne Sperre aus mehreren Threads lesbar.
module uim.drummachine.application.services.translation_service;

import std.algorithm : sort, SwapStrategy;
import std.array : replace;
import std.conv : ConvException, to;
import std.string : indexOf, split, strip;
import std.traits : EnumMembers;
import uim.drummachine.domain.enumerations.language;
import uim.drummachine.ports.repositories.translation_repository : ITranslationRepository;
import uim.drummachine.ports.services.translator : ITranslator;

final class TranslationService : ITranslator
{
    private string[string][Language] catalogs;

    this(ITranslationRepository[] sources...)
    {
        foreach (language; EnumMembers!Language)
        {
            string[string] merged;
            foreach (source; sources)
                foreach (key, value; source.load(language))
                    merged[key] = value;
            catalogs[language] = merged;
        }
    }

    string text(Language language, string key, string[] args...) const @safe
    {
        string result = key;
        if (auto hit = key in catalogs[language])
            result = *hit;
        else if (auto hit = key in catalogs[Language.english])
            result = *hit;
        foreach (i, arg; args)
            result = result.replace("{" ~ i.to!string ~ "}", arg);
        return result;
    }

    Language negotiate(string acceptLanguage, Language fallback) const @safe
    {
        static struct Choice
        {
            Language language;
            double quality = 1;
        }

        Choice[] choices;
        foreach (entry; acceptLanguage.split(','))
        {
            immutable semi = entry.indexOf(';');
            Choice c;
            if (!tryParseLanguage(semi < 0 ? entry : entry[0 .. semi], c.language))
                continue;
            immutable q = semi < 0 ? -1 : entry.indexOf("q=", semi);
            if (q >= 0)
            {
                try
                    c.quality = entry[q + 2 .. $].strip.to!double;
                catch (ConvException)
                    continue;
            }
            if (c.quality > 0)
                choices ~= c;
        }
        if (!choices.length)
            return fallback;
        choices.sort!((a, b) => a.quality > b.quality, SwapStrategy.stable);
        return choices[0].language;
    }
}
