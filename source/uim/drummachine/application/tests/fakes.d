/// Fake-Adapter: Die Tests laufen ohne Ton, MIDI und Dateisystem.
module uim.drummachine.application.tests.fakes;

version (unittest):

import uim.drummachine.application.dtos.settings : Settings;
import uim.drummachine.application.usecases.control_drum_machine;
import uim.drummachine.persistence.repositories.memory_pattern_repository;
import uim.drummachine.ports.gateways.audio_output;
import uim.drummachine.ports.gateways.midi_input;
import uim.drummachine.ports.repositories.settings_repository;
import uim.drummachine.ports.storages.wav_storage;

final class FakeWav : IWavStorage
{
    const(ubyte)[] last;
    string write(string name, const(ubyte)[] wav)
    {
        last = wav;
        return name ~ ".wav";
    }
}

final class FakeAudio : IAudioOutput
{
    RenderCallback render;
    bool start(int, RenderCallback r) { render = r; return true; }
    void stop() {}
}

final class FakeMidi : IMidiInput
{
    void delegate(MidiEvent) sink;
    bool start(void delegate(MidiEvent) s) { sink = s; return true; }
    MidiSource[] sources() { return [MidiSource(20, 0, "Pad", false)]; }
    bool connect(int, int) { return true; }
    bool disconnect(int, int) { return true; }
}

final class FakeSettings : ISettingsRepository
{
    Settings stored;
    int saves;
    Settings load() { return stored; }
    void save(in Settings s) { stored = s; saves++; }
}

struct Fixture
{
    FakeWav wav;
    FakeAudio audio;
    FakeMidi midi;
    FakeSettings settings;
    ControlDrumMachine machine;

    static Fixture create(Settings stored = Settings.init)
    {
        Fixture f = {new FakeWav, new FakeAudio, new FakeMidi, new FakeSettings};
        f.settings.stored = stored;
        f.machine = new ControlDrumMachine(new MemoryPatternRepository, f.wav, f.audio, f.midi,
                f.settings);
        f.machine.startAudio();
        f.machine.startMidi();
        return f;
    }

    /// Rechnet `n` Samples und liefert den lautesten Wert.
    float render(int n = 2000)
    {
        import std.math : abs;

        auto buf = new float[n];
        audio.render(buf);
        float peak = 0;
        foreach (x; buf)
            if (abs(x) > peak)
                peak = abs(x);
        return peak;
    }
}
