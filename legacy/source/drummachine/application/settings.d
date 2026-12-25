/// Application: lokal gespeicherte Benutzereinstellungen (Wertetyp).
module drummachine.application.settings;

import drummachine.domain.model : TRACKS, defaultVolumes;

enum DEFAULT_LANGUAGE = "en";
immutable string[] supportedLanguages = ["en", "de"];

struct Settings
{
    string language = DEFAULT_LANGUAGE;
    int midiBaseNote = 36;
    int[TRACKS] volumes = defaultVolumes;
    bool[TRACKS] muted;
    int windowWidth = 1250;
    int windowHeight = 820;
    string lastPattern = "pattern1";
}
