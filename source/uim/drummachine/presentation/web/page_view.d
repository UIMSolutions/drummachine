/// Daten und Hilfsfunktionen für die Diet-Vorlagen.
module uim.drummachine.presentation.web.page_view;

import std.conv : to;
import std.traits : EnumMembers;
import uim.drummachine.application.dtos.app_info : AppInfo;
import uim.drummachine.application.dtos.machine_state : MachineState;
import uim.drummachine.application.dtos.settings : MAX_MIDI_BASE_NOTE;
import uim.drummachine.domain.enumerations.language;
import uim.drummachine.domain.types.instruments : instrumentNames;
import uim.drummachine.domain.types.limits;
import uim.drummachine.ports.gateways.midi_input : MidiSource;
import uim.drummachine.ports.services.translator : ITranslator;

struct PageView
{
    alias Info = AppInfo;
    alias instruments = instrumentNames;
    enum steps = STEPS, minBpm = MIN_BPM, maxBpm = MAX_BPM, maxBaseNote = MAX_MIDI_BASE_NOTE;
    static immutable languages = [EnumMembers!Language];
    static immutable helpTopics = [
        "grid", "tracks", "transport", "midi", "patterns", "text", "settings"
    ];

    Language language;
    bool desktop; /// Fenster statt Browser
    string assetVersion;
    MachineState state;
    string[] patterns;
    string patternName; /// zuletzt gespeichert oder geladen
    string patternText;
    MidiSource[] midiSources;
    const ITranslator translator;

@safe:

    string t(string key, string[] args...) const { return translator.text(language, key, args); }
    string code(Language l) const { return l; }
    string name(Language l) const { return l.nativeName; }
    string asset(string file) const { return "/assets/" ~ file ~ "?v=" ~ assetVersion; }
    string sourceId(in MidiSource s) const { return s.client.to!string ~ ":" ~ s.port.to!string; }
    string cellLabel(size_t track, size_t step) const
    {
        return t("grid.cell", (track + 1).to!string, (step + 1).to!string);
    }

    /// Text zu einem Hilfethema mit den aktuellen Werten.
    string help(string topic) const
    {
        final switch (topic)
        {
        case "grid", "patterns", "text":
            return t("help." ~ topic);
        case "settings":
            return t(desktop ? "help.settings.desktop" : "help.settings.server");
        case "tracks":
            return t("help.tracks", instruments.length.to!string);
        case "transport":
            return t("help.transport", minBpm.to!string, maxBpm.to!string);
        case "midi":
            immutable base = state.midiBaseNote;
            return t("help.midi", base.to!string, (base + TRACKS - 1).to!string);
        }
    }
}
