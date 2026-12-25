/// Zustand der Drum Machine, wie ihn Oberflächen und die REST-Schnittstelle sehen.
module uim.drummachine.application.dtos.machine_state;

struct TrackState
{
    int instrument; /// Index in `instrumentNames`
    string steps; /// 16 Zeichen: `x` = Schlag, `.` = Pause
    int volume; /// 0..100
    bool muted;
    int hits; /// zählt Live-Anschläge
}

struct MachineState
{
    int bpm;
    bool playing;
    bool recording;
    int step; /// 0..15, -1 = gestoppt
    bool audioAvailable;
    bool midiAvailable;
    int midiBaseNote;
    int midiEvents; /// zählt eingegangene MIDI-Ereignisse
    TrackState[] tracks;
}
