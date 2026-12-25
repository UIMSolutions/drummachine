/// Einstellungen als Textdatei, standardmäßig
/// `$XDG_CONFIG_HOME/d-drummachine/settings.conf` bzw. `~/.config/...`.
module uim.drummachine.persistence.repositories.file_settings_repository;

import std.file : exists, readText;
import std.path : buildPath, expandTilde;
import std.process : environment;
import uim.drummachine.application.dtos.settings : Settings;
import uim.drummachine.persistence.mappers.settings_mapper;
import uim.drummachine.persistence.storages.atomic_file : replaceFile;
import uim.drummachine.ports.repositories.settings_repository : ISettingsRepository;

final class FileSettingsRepository : ISettingsRepository
{
    private string path;

    /// `path` leer: Standardort im Konfigurationsordner des Benutzers.
    this(string path = "") { this.path = path.length ? path : defaultPath(); }

    static string defaultPath()
    {
        auto base = environment.get("XDG_CONFIG_HOME", "");
        if (base.length == 0)
            base = expandTilde("~/.config");
        return buildPath(base, "d-drummachine", "settings.conf");
    }

    Settings load() { return path.exists ? parseSettings(path.readText) : Settings.init; }
    void save(in Settings s) { replaceFile(path, formatSettings(s)); }
}
