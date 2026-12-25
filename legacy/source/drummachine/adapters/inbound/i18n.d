/// Inbound-Adapter: Oberflächentexte in Englisch (Standard) und Deutsch.
/// Neue Sprache: weitere `Texts`-Instanz anlegen und in `textsFor`/`languages` eintragen.
module drummachine.adapters.inbound.i18n;

import std.conv : to;
import std.array : join;
import std.format : format;
import drummachine.domain.model : TRACKS, MIN_BPM, MAX_BPM, instrumentNames;
import drummachine.application.errors;

/// Alle übersetzbaren Texte. Platzhalter: `%s` (Text) bzw. `%d` (Zahl).
struct Texts
{
    string languageLabel;
    string play, stop, record, help;
    string playTip, stopTip, recordTip, helpTip;

    string refreshTip, connect, disconnect, baseNote, baseNoteTip;
    string midiUnavailable, midiInfoTip, midiEvents;
    string midiConnected, midiConnectFailed, midiDisconnected;

    string instrumentTip, cellTip, muteTip, volumeTip;

    string name, save, delete_, clear, exportWav, saveTip;
    string statusSaved, statusDeleted, statusCleared, statusWavWritten, statusLoaded;

    string gridToText, textToGrid, copyText;
    string statusTextFromGrid, statusGridFromText, statusCopied;

    string startHint, languageChanged, helpTitle, close;

    string errInvalidName, errPatternNotFound, errUnknownInstrument;

    /// Hilfetext (Pango-Markup); `baseNote` = aktuelle MIDI-Basisnote.
    string function(int baseNote) helpMarkup;
}

/// Sprachen in der Reihenfolge der Auswahlliste: Code und Name in der eigenen Sprache.
immutable string[2][] languages = [["en", "English"], ["de", "Deutsch"]];

/// Texte für einen Sprachcode; unbekannte Codes fallen auf Englisch zurück.
ref immutable(Texts) textsFor(string lang)
{
    return lang == "de" ? DE : EN;
}

/// Übersetzt einen fachlichen Fehler; andere Ausnahmen liefern ihre (englische) Meldung.
string errorText(ref immutable Texts tr, Exception e)
{
    if (auto de = cast(DrumMachineException) e)
        final switch (de.code)
        {
        case ErrorCode.invalidName:
            return tr.errInvalidName;
        case ErrorCode.patternNotFound:
            return format(tr.errPatternNotFound, de.detail);
        case ErrorCode.unknownInstrument:
            return tr.errUnknownInstrument;
        }
    return e.msg;
}

private enum CC_RANGE = "70–77"; // MIDI_VOLUME_CC_BASE .. +7, siehe drum_machine_service

immutable Texts EN = {
    languageLabel: "Language:",
    play: "Play", stop: "Stop", record: "● Record", help: "Help",
    playTip: "Start playback (Ctrl+Space)",
    stopTip: "Stop playback (Ctrl+Space)",
    recordTip: "While playing, write live hits (MIDI, Alt+1…8) into the grid (Ctrl+R)",
    helpTip: "Usage, keyboard shortcuts and MIDI mapping (F1)",

    refreshTip: "Rescan MIDI devices",
    connect: "Connect", disconnect: "Disconnect", baseNote: "Base note:",
    baseNoteTip: "This note plays track 1, the following notes play tracks 2–8",
    midiUnavailable: "MIDI unavailable (ALSA/libasound missing)",
    midiInfoTip: "CC " ~ CC_RANGE ~ ": volume of tracks 1–8 · MIDI Start/Stop control playback",
    midiEvents: "MIDI events: %d",
    midiConnected: "MIDI connected: %s",
    midiConnectFailed: "MIDI connection failed: %s",
    midiDisconnected: "MIDI disconnected: %s",

    instrumentTip: "Instrument of this track",
    cellTip: "Track %d, step %d",
    muteTip: "Mute track", volumeTip: "Track volume",

    name: "Name:", save: "Save", delete_: "Delete", clear: "Clear", exportWav: "Export WAV",
    saveTip: "Save the pattern under this name (Ctrl+S)",
    statusSaved: "Saved: %s", statusDeleted: "Deleted: %s", statusCleared: "Grid cleared",
    statusWavWritten: "WAV written: %s", statusLoaded: "Loaded: %s",

    gridToText: "Grid → Text", textToGrid: "Text → Grid", copyText: "Copy text",
    statusTextFromGrid: "Text created from grid",
    statusGridFromText: "Grid taken from text",
    statusCopied: "Text copied to clipboard",

    startHint: "Press F1 or “Help” for usage, keyboard shortcuts and MIDI mapping.",
    languageChanged: "Language: English",
    helpTitle: "Help – D Drum Machine", close: "Close",

    errInvalidName: "Invalid name (allowed: letters, digits, - and _)",
    errPatternNotFound: "Pattern not found: %s",
    errUnknownInstrument: "Unknown instrument",

    helpMarkup: &helpEn,
};

immutable Texts DE = {
    languageLabel: "Sprache:",
    play: "Play", stop: "Stop", record: "● Aufnahme", help: "Hilfe",
    playTip: "Wiedergabe starten (Strg+Leertaste)",
    stopTip: "Wiedergabe stoppen (Strg+Leertaste)",
    recordTip: "Live gespielte Anschläge (MIDI, Alt+1…8) beim Abspielen ins Raster schreiben (Strg+R)",
    helpTip: "Bedienung, Tastenkürzel und MIDI-Belegung (F1)",

    refreshTip: "MIDI-Geräte neu einlesen",
    connect: "Verbinden", disconnect: "Trennen", baseNote: "Basisnote:",
    baseNoteTip: "Diese Note spielt Spur 1, die folgenden Noten die Spuren 2–8",
    midiUnavailable: "MIDI nicht verfügbar (ALSA/libasound fehlt)",
    midiInfoTip: "CC " ~ CC_RANGE ~ ": Lautstärke Spur 1–8 · MIDI Start/Stop steuern den Transport",
    midiEvents: "MIDI-Ereignisse: %d",
    midiConnected: "MIDI verbunden: %s",
    midiConnectFailed: "MIDI-Verbindung fehlgeschlagen: %s",
    midiDisconnected: "MIDI getrennt: %s",

    instrumentTip: "Instrument dieser Spur",
    cellTip: "Spur %d, Step %d",
    muteTip: "Spur stummschalten", volumeTip: "Lautstärke der Spur",

    name: "Name:", save: "Speichern", delete_: "Löschen", clear: "Leeren",
    exportWav: "WAV exportieren",
    saveTip: "Pattern unter diesem Namen speichern (Strg+S)",
    statusSaved: "Gespeichert: %s", statusDeleted: "Gelöscht: %s", statusCleared: "Raster geleert",
    statusWavWritten: "WAV geschrieben: %s", statusLoaded: "Geladen: %s",

    gridToText: "Raster → Text", textToGrid: "Text → Raster", copyText: "Text kopieren",
    statusTextFromGrid: "Text aus Raster erzeugt",
    statusGridFromText: "Raster aus Text übernommen",
    statusCopied: "Text in die Zwischenablage kopiert",

    startHint: "F1 oder „Hilfe“ zeigt Bedienung, Tastenkürzel und MIDI-Belegung.",
    languageChanged: "Sprache: Deutsch",
    helpTitle: "Hilfe – D Drum Machine", close: "Schließen",

    errInvalidName: "Ungültiger Name (erlaubt: Buchstaben, Ziffern, - und _)",
    errPatternNotFound: "Pattern nicht gefunden: %s",
    errUnknownInstrument: "Unbekanntes Instrument",

    helpMarkup: &helpDe,
};

private string noteRange(int base)
{
    return base.to!string ~ "–" ~ (base + TRACKS - 1).to!string;
}

private string helpEn(int base)
{
    return `<big><b>D Drum Machine</b></big>
16 steps · 8 tracks · ` ~ instrumentNames.length.to!string ~ ` instruments

<b>Grid</b>
• Click a cell to switch the step on (green) or off.
• Keyboard: move to a cell with <tt>Tab</tt> / arrow keys, toggle it with <tt>Space</tt>.
• The dots above the grid show the current step (orange).
• <b>M</b> mutes a track, the slider next to it sets its volume.

<b>Instruments</b>
The drop-down at the start of each row selects the track's instrument; you hear it once when
you change it. The same instrument may be used on several tracks. The assignment is saved
with the pattern.
<small>` ~ instrumentNames.join(", ") ~ `</small>

<b>Transport</b>
• <b>Play</b> / <b>Stop</b>, tempo with the BPM slider (` ~ MIN_BPM.to!string ~ `–`
        ~ MAX_BPM.to!string ~ `).
• <b>● Record</b>: while playing, live hits (MIDI or <tt>Alt+1…8</tt>) are written into the
  grid, rounded to the nearest step.

<b>Keyboard shortcuts</b>
<tt>F1                </tt>this help
<tt>Ctrl+Space        </tt>play / stop
<tt>Ctrl+R            </tt>record on/off
<tt>Ctrl+S            </tt>save pattern
<tt>Alt+1 … Alt+8     </tt>play track 1–8 live
<tt>Tab / arrow keys  </tt>move to the next cell or button
<tt>Space             </tt>press the focused cell or button

<b>MIDI</b>
The app appears as ALSA port <tt>D Drum Machine:MIDI In</tt> and connects to attached devices
on start. Other sources: select them in the MIDI bar and press <b>Connect</b>
(✔ = connected, ↻ rescans devices), or use <tt>aconnect</tt>.
• Notes ` ~ noteRange(base) ~ ` play tracks 1–8 (change via <b>Base note</b>), velocity-sensitive.
• CC ` ~ CC_RANGE ~ ` set the volume of tracks 1–8.
• MIDI Start / Continue / Stop control playback.
The green dot at the start of a row lights up on every hit.

<b>Managing patterns</b>
• Enter a name, <b>Save</b> creates <tt>patterns/&lt;name&gt;.pat</tt>
  (allowed: letters, digits, - and _).
• Click a name in the list to load the pattern; <b>Delete</b> removes it.
• <b>Clear</b> empties the grid, <b>Export WAV</b> writes 4 loops to
  <tt>patterns/&lt;name&gt;.wav</tt>.

<b>Text format</b>
<b>Grid → Text</b> shows the pattern as text, <b>Text → Grid</b> applies it.
One line per track, key = instrument, <tt>x</tt> = hit, <tt>.</tt> = rest:
<tt>bpm=120
Kick=x...x...x...x...
Snare=....x.......x...</tt>

<b>Settings</b>
Language, MIDI base note, volumes, mute, window size and the last pattern name are stored
locally in <tt>~/.config/d-drummachine/settings.conf</tt>.`;
}

private string helpDe(int base)
{
    return `<big><b>D Drum Machine</b></big>
16 Steps · 8 Spuren · ` ~ instrumentNames.length.to!string ~ ` Instrumente

<b>Raster</b>
• Klick auf ein Feld schaltet den Step an (grün) oder aus.
• Tastatur: mit <tt>Tab</tt> / Pfeiltasten zu einem Feld wechseln, mit <tt>Leertaste</tt> umschalten.
• Die Punkte über dem Raster zeigen den laufenden Step (orange).
• <b>M</b> schaltet eine Spur stumm, der Regler rechts daneben setzt ihre Lautstärke.

<b>Instrumente</b>
Die Auswahlliste links in jeder Zeile legt das Instrument der Spur fest; beim Wechsel ist es
einmal zu hören. Dasselbe Instrument darf auf mehreren Spuren liegen. Die Belegung wird mit
dem Pattern gespeichert.
<small>` ~ instrumentNames.join(", ") ~ `</small>

<b>Transport</b>
• <b>Play</b> / <b>Stop</b>, Tempo mit dem BPM-Regler (` ~ MIN_BPM.to!string ~ `–`
        ~ MAX_BPM.to!string ~ `).
• <b>● Aufnahme</b>: Während Play laufen, werden live gespielte Anschläge (MIDI oder
  <tt>Alt+1…8</tt>) auf den nächsten Step gerundet ins Raster geschrieben.

<b>Tastenkürzel</b>
<tt>F1                 </tt>diese Hilfe
<tt>Strg+Leertaste     </tt>Play / Stop
<tt>Strg+R             </tt>Aufnahme an/aus
<tt>Strg+S             </tt>Pattern speichern
<tt>Alt+1 … Alt+8      </tt>Spur 1–8 live anspielen
<tt>Tab / Pfeiltasten  </tt>zum nächsten Feld oder Knopf
<tt>Leertaste          </tt>Feld bzw. Knopf mit Fokus betätigen

<b>MIDI</b>
Die App erscheint als ALSA-Port <tt>D Drum Machine:MIDI In</tt> und verbindet sich beim Start
selbst mit angeschlossenen Geräten. Weitere Quellen: in der MIDI-Leiste auswählen und
<b>Verbinden</b> (✔ = verbunden, ↻ liest neue Geräte ein) oder per <tt>aconnect</tt>.
• Noten ` ~ noteRange(base) ~ ` spielen Spur 1–8 (änderbar über <b>Basisnote</b>), mit Anschlagstärke.
• CC ` ~ CC_RANGE ~ ` regeln die Lautstärke von Spur 1–8.
• MIDI Start / Continue / Stop steuern die Wiedergabe.
Der grüne Punkt links in einer Zeile leuchtet bei jedem Anschlag.

<b>Patterns verwalten</b>
• Namen eingeben, <b>Speichern</b> legt <tt>patterns/&lt;name&gt;.pat</tt> an
  (erlaubt: Buchstaben, Ziffern, - und _).
• Klick auf einen Namen in der Liste lädt das Pattern; <b>Löschen</b> entfernt es.
• <b>Leeren</b> löscht alle Steps, <b>WAV exportieren</b> schreibt 4 Durchläufe nach
  <tt>patterns/&lt;name&gt;.wav</tt>.

<b>Textformat</b>
<b>Raster → Text</b> zeigt das Pattern als Text, <b>Text → Raster</b> übernimmt ihn.
Eine Zeile pro Spur, Schlüssel = Instrument, <tt>x</tt> = Schlag, <tt>.</tt> = Pause:
<tt>bpm=120
Kick=x...x...x...x...
Snare=....x.......x...</tt>

<b>Einstellungen</b>
Sprache, MIDI-Basisnote, Lautstärken, Mute, Fenstergröße und der letzte Pattern-Name werden
lokal in <tt>~/.config/d-drummachine/settings.conf</tt> gespeichert.`;
}

unittest // jede Sprache hat jeden Text
{
    foreach (lang; languages)
    {
        auto tr = &textsFor(lang[0]);
        foreach (i, field; tr.tupleof)
        {
            static if (is(typeof(field) : string))
                assert(field.length > 0, lang[0] ~ ": " ~ __traits(identifier, Texts.tupleof[i]));
            else
                assert(field !is null);
        }
        assert(tr.helpMarkup(36).length > 0);
    }
    assert(&textsFor("xx") is &EN); // Rückfall auf Englisch
}

unittest // Fehlertexte
{
    auto e = new DrumMachineException(ErrorCode.patternNotFound, "abc");
    assert(errorText(DE, e) == "Pattern nicht gefunden: abc");
    assert(errorText(EN, e) == "Pattern not found: abc");
}

unittest // MIDI-CC-Bereich im Text passt zur Belegung im Service
{
    import drummachine.application.drum_machine_service : MIDI_VOLUME_CC_BASE;

    assert(CC_RANGE == MIDI_VOLUME_CC_BASE.to!string ~ "–" ~ (MIDI_VOLUME_CC_BASE + TRACKS - 1).to!string);
}
