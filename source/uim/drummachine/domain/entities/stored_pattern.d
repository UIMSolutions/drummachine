/// Entität: ein unter einem Namen abgelegtes Pattern. Der Name ist die Identität.
module uim.drummachine.domain.entities.stored_pattern;

import uim.drummachine.domain.types.pattern_data : PatternData;

struct StoredPattern
{
    string name;
    PatternData data;
}

/// Entfernt alles außer ASCII-Buchstaben, Ziffern, - und _ (verhindert auch Pfadangaben).
string sanitizeName(string s) pure @safe
{
    import std.ascii : isAlphaNum;

    enum maxLength = 64;
    string o;
    foreach (c; s)
        if (o.length < maxLength && (isAlphaNum(c) || c == '-' || c == '_'))
            o ~= c;
    return o;
}
