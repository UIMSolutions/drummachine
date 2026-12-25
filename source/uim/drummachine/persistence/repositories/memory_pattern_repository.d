/// Patterns nur im Arbeitsspeicher (Tests, Vorführbetrieb mit `storage: memory`).
module uim.drummachine.persistence.repositories.memory_pattern_repository;

import std.algorithm : sort;
import uim.drummachine.domain.entities.stored_pattern : StoredPattern;
import uim.drummachine.ports.repositories.pattern_repository : IPatternRepository;

final class MemoryPatternRepository : IPatternRepository
{
    private StoredPattern[string] items;

@safe:

    string[] names()
    {
        auto result = items.keys;
        result.sort();
        return result;
    }

    bool exists(string name) { return (name in items) !is null; }

    StoredPattern getById(string name)
    {
        if (auto p = name in items)
            return *p;
        throw new Exception("Pattern not found: " ~ name);
    }

    void save(StoredPattern p) { items[p.name] = p; }
    void remove(StoredPattern p) { items.remove(p.name); }
}
