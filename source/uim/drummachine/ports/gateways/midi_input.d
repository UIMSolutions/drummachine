/// Port: MIDI-Eingang.
module uim.drummachine.ports.gateways.midi_input;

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

interface IMidiInput
{
    /// Öffnet den Eingang und verbindet automatisch mit Hardware-Quellen.
    /// `sink` wird aus einem Hintergrund-Thread aufgerufen.
    bool start(void delegate(MidiEvent) sink);
    MidiSource[] sources();
    bool connect(int client, int port);
    bool disconnect(int client, int port);
}
