/// Eingehender Port: alles, was eine Oberfläche mit der Drum Machine tun kann.
/// Ungültige Angaben führen zu einer DrumMachineException.
module uim.drummachine.ports.usecases.drum_machine;

import uim.drummachine.application.dtos.machine_state : MachineState;
import uim.drummachine.application.dtos.settings : Settings;
import uim.drummachine.domain.types.pattern_data : PatternData;
import uim.drummachine.ports.gateways.midi_input : MidiSource;

interface IDrumMachine
{
    // Transport
    void play();
    void stop();
    void setBpm(int bpm);
    void setRecording(bool on);

    // Raster und Spuren
    void setStep(int track, int step, bool on);
    void setInstrument(int track, int instrument);
    void setVolume(int track, int volume);
    void setMuted(int track, bool muted);
    void clear();

    /// Spielt eine Spur sofort an (bei Aufnahme und Wiedergabe auch ins Raster).
    void trigger(int track, int velocity = 100);

    MachineState state();
    PatternData snapshot();
    void apply(in PatternData data);

    // MIDI
    MidiSource[] midiSources();
    bool connectMidi(int client, int port);
    bool disconnectMidi(int client, int port);
    void setMidiBaseNote(int note);

    // Patterns verwalten; Rückgabe ist der bereinigte Name
    string[] listPatterns();
    string savePattern(string name);
    string loadPattern(string name);
    string deletePattern(string name);

    // Austauschen
    string patternText();
    void applyText(string text);
    /// Pattern als WAV-Datei im Speicher.
    immutable(ubyte)[] renderWav(int loops = 4);
    /// Schreibt die WAV-Datei auf diesen Rechner; liefert den Pfad.
    string exportWav(string name, int loops = 4);

    // Einstellungen
    Settings settings();
    void setLanguage(string code);
    void setWindowSize(int width, int height);
    /// Schreibt Mixer, MIDI, Sprache, Fenster und letztes Pattern weg.
    void saveSettings();
}
