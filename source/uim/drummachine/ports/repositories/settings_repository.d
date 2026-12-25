/// Ausgehender Port: Benutzereinstellungen ablegen.
module uim.drummachine.ports.repositories.settings_repository;

import uim.drummachine.application.dtos.settings : Settings;

interface ISettingsRepository
{
    /// Liefert die gespeicherten Einstellungen oder Standardwerte.
    Settings load();
    void save(in Settings s);
}
