/// Ausgehender Port: Quelle für Übersetzungen.
module uim.drummachine.ports.repositories.translation_repository;

import uim.drummachine.domain.enumerations.language : Language;

interface ITranslationRepository
{
    /// Texte einer Sprache; leer, wenn die Quelle keine hat.
    string[string] load(Language language);
}
