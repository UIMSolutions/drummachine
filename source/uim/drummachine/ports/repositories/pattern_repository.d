/// Ausgehender Port: Patterns dauerhaft ablegen. Schlüssel ist der (bereinigte) Name.
module uim.drummachine.ports.repositories.pattern_repository;

import uim.domains.domain.entities.repository : IEntityRepository;
import uim.drummachine.domain.entities.stored_pattern : StoredPattern;

interface IPatternRepository : IEntityRepository!(StoredPattern, string)
{
    /// Namen aller Patterns, sortiert.
    string[] names() @safe;
}
