/// Tests der Use Cases mit Fake-Adaptern (läuft ohne GUI, SDL und Dateisystem): dub test
module drummachine.application.service_test;

version (unittest)
{
    import std.math : fabs;
    import std.string : indexOf;
    import drummachine.domain.model;
    import drummachine.domain.sequencer;
    import drummachine.application.drum_machine_service;
    import drummachine.application.ports;
    import drummachine.application.settings;

    private final class FakeRepo : IPatternRepository
    {
        PatternData[string] store;
        string[] list() { return store.keys; }
        bool exists(string n) { return (n in store) !is null; }
        PatternData load(string n) { return store[n]; }
        void save(string n, in PatternData d) { store[n] = d; }
        void remove(string n) { store.remove(n); }
    }

    private final class FakeWav : IWavExporter
    {
        size_t lastLen;
        string write(string name, const(float)[] samples, int rate)
        {
            lastLen = samples.length;
            return name ~ ".wav";
        }
    }

    private final class FakeAudio : IAudioOutput
    {
        bool start(Sequencer s) { return true; }
    }

    private final class FakeMidi : IMidiInput
    {
        void delegate(MidiEvent) sink;
        bool start(void delegate(MidiEvent) s) { sink = s; return true; }
        MidiSource[] sources() { return []; }
        bool connect(int c, int p) { return true; }
        bool disconnect(int c, int p) { return true; }
    }

    private final class FakeSettings : ISettingsStore
    {
        Settings stored;
        int saves;
        Settings load() { return stored; }
        void save(in Settings s) { stored = s; saves++; }
    }

    private DrumMachineService makeService(Pattern p, Mixer m, Sequencer seq,
            IWavExporter wav = new FakeWav, IMidiInput midi = new FakeMidi,
            ISettingsStore settings = new FakeSettings)
    {
        return new DrumMachineService(p, m, seq, new FakeRepo, wav, new FakeAudio, midi, settings);
    }

    unittest // Einstellungen: laden übernimmt Mixer/MIDI, speichern sammelt den Zustand ein
    {
        auto p = new Pattern;
        auto m = new Mixer;
        auto store = new FakeSettings;
        store.stored.language = "de";
        store.stored.midiBaseNote = 60;
        store.stored.volumes[2] = 10;
        store.stored.muted[5] = true;
        auto svc = makeService(p, m, new Sequencer(p, m), new FakeWav, new FakeMidi, store);

        auto s = svc.loadSettings();
        assert(s.language == "de");
        assert(svc.midiBaseNote == 60 && svc.volume(2) == 10 && svc.isMuted(5));

        svc.setVolume(0, 33);
        s.language = "en";
        svc.saveSettings(s);
        assert(store.saves == 1);
        assert(store.stored.language == "en" && store.stored.volumes[0] == 33);
        assert(store.stored.muted[5]);
    }

    unittest // Fehler tragen Codes (für übersetzte Meldungen)
    {
        import drummachine.application.errors;

        auto p = new Pattern;
        auto m = new Mixer;
        auto svc = makeService(p, m, new Sequencer(p, m));
        try
        {
            svc.loadPattern("nope");
            assert(false);
        }
        catch (DrumMachineException e)
        {
            assert(e.code == ErrorCode.patternNotFound && e.detail == "nope");
        }
    }

    private float peakOf(const float[] buf)
    {
        float peak = 0;
        foreach (x; buf)
            if (fabs(x) > peak)
                peak = fabs(x);
        return peak;
    }

    unittest // Instrument wechseln, speichern und laden
    {
        auto p = new Pattern;
        auto m = new Mixer;
        auto svc = makeService(p, m, new Sequencer(p, m));
        svc.setInstrument(2, instrumentIndex("Crash"));
        svc.savePattern("inst");
        svc.setInstrument(2, 0);
        svc.loadPattern("inst");
        assert(svc.instrument(2) == instrumentIndex("Crash"));
        assert(svc.patternText().indexOf("Crash=") >= 0);
    }

    unittest // MIDI: Note spielt Spur an, CC regelt Lautstärke, Start/Stop
    {
        auto p = new Pattern;
        auto m = new Mixer;
        auto seq = new Sequencer(p, m);
        auto midi = new FakeMidi;
        auto svc = makeService(p, m, seq, new FakeWav, midi);
        assert(svc.startMidi());

        float[2000] buf;
        seq.render(buf[]);
        assert(peakOf(buf[]) == 0); // gestoppt, leeres Raster: still

        midi.sink(MidiEvent(MidiEvent.Kind.noteOn, 9, DEFAULT_MIDI_BASE_NOTE, 120));
        seq.render(buf[]);
        assert(peakOf(buf[]) > 0.01f);
        assert(svc.midiLastTrack == 0);

        midi.sink(MidiEvent(MidiEvent.Kind.controller, 0, MIDI_VOLUME_CC_BASE + 3, 0));
        assert(svc.volume(3) == 0);
        midi.sink(MidiEvent(MidiEvent.Kind.controller, 0, MIDI_VOLUME_CC_BASE + 3, 127));
        assert(svc.volume(3) == 100);

        midi.sink(MidiEvent(MidiEvent.Kind.start));
        seq.render(buf[0 .. 1]);
        assert(svc.currentStep == 0);
        midi.sink(MidiEvent(MidiEvent.Kind.stop));
        seq.render(buf[0 .. 1]);
        assert(svc.currentStep == -1);
    }

    unittest // Aufnahme: Live-Anschlag landet im Raster
    {
        auto p = new Pattern;
        auto m = new Mixer;
        auto seq = new Sequencer(p, m);
        auto svc = makeService(p, m, seq);
        svc.setRecording(true);
        svc.play();
        float[10] buf;
        seq.render(buf[]); // Step 0 läuft
        svc.trigger(5, 100);
        seq.render(buf[]);
        assert(svc.step(5, 0));
    }

    unittest // speichern, leeren, laden
    {
        auto p = new Pattern;
        auto m = new Mixer;
        auto seq = new Sequencer(p, m);
        auto svc = makeService(p, m, seq);

        svc.setStep(0, 0, true);
        svc.setBpm(140);
        assert(svc.savePattern("my pattern!") == "mypattern");
        assert(svc.listPatterns() == ["mypattern"]);

        svc.clear();
        assert(!svc.step(0, 0));

        svc.loadPattern("mypattern");
        assert(svc.step(0, 0));
        assert(svc.bpm == 140);
    }

    unittest // Sequencer liefert Audio, Mute macht still
    {
        auto p = new Pattern;
        auto m = new Mixer;
        auto seq = new Sequencer(p, m);
        p.set(0, 0, true);
        seq.play();

        float[2000] buf;
        seq.render(buf[]);
        float peak = 0;
        foreach (x; buf)
            if (fabs(x) > peak)
                peak = fabs(x);
        assert(peak > 0.01f);

        auto seq2 = new Sequencer(p, m);
        m.setMuted(0, true);
        seq2.play();
        seq2.render(buf[]);
        foreach (x; buf)
            assert(x == 0);
    }

    unittest // WAV-Export geht über den Port
    {
        auto p = new Pattern;
        auto m = new Mixer;
        auto wav = new FakeWav;
        auto svc = makeService(p, m, new Sequencer(p, m), wav);
        assert(svc.exportWav("", 1) == "pattern.wav");
        assert(wav.lastLen > 0);
    }
}
