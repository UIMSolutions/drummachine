/// Application: Ports (Schnittstellen), die die Adapter implementieren.
module drummachine.application.ports;

import drummachine.domain.model : PatternData;
import drummachine.domain.sequencer : Sequencer;
import drummachine.application.settings : Settings;

/// Ausgehender Port: Benutzereinstellungen lokal ablegen.
interface ISettingsStore
{
    /// Liefert die gespeicherten Einstellungen oder Standardwerte.
    Settings load();
    void save(in Settings s);
}

/// Ausgehender Port: Pattern dauerhaft ablegen.
interface IPatternRepository
{
    string[] list();
    bool exists(string name);
    PatternData load(string name);
    void save(string name, in PatternData data);
    void remove(string name);
}

/// Ausgehender Port: Audio-Ausgabegerät. Zieht Samples vom Sequencer.
interface IAudioOutput
{
    bool start(Sequencer source);
}

/// Ausgehender Port: gerenderte Samples als Audiodatei ausgeben; liefert den Zielpfad.
interface IWavExporter
{
    string write(string name, const(float)[] samples, int sampleRate);
}

/// Ein eingehendes MIDI-Ereignis (geräteunabhängig).
struct MidiEvent
{
    enum Kind
    {
        noteOn,
        noteOff,
        controller,
        start,
        stop,
        continue_,
    }

    Kind kind;
    int channel; /// 0..15
    int data1; /// Note bzw. Controller-Nummer
    int data2; /// Velocity bzw. Controller-Wert
}

/// Eine MIDI-Quelle (Gerät/Port), mit der sich der Eingang verbinden kann.
struct MidiSource
{
    int client;
    int port;
    string name;
    bool connected;
}

/// Port: MIDI-Eingang. `sink` wird aus einem Hintergrund-Thread aufgerufen.
interface IMidiInput
{
    /// Öffnet den Eingang und verbindet automatisch mit Hardware-Quellen.
    bool start(void delegate(MidiEvent) sink);
    MidiSource[] sources();
    bool connect(int client, int port);
    bool disconnect(int client, int port);
}
