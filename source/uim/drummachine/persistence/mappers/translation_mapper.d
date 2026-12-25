/// Wandelt eine Übersetzungsdatei (flaches JSON-Objekt) in eine Tabelle Schlüssel -> Text.
module uim.drummachine.persistence.mappers.translation_mapper;

import uim.drummachine.domain.enumerations.language : Language;
import uim.foundation.i18n : catalogFromJSON, Locale;

string[string] toCatalog(Language language, string json)
{
    const catalog = catalogFromJSON(Locale(language), json);
    string[string] result;
    foreach (key; catalog.keys)
    {
        string text;
        catalog.tryGet(key, text);
        result[key] = text;
    }
    return result;
}
