/// Application: Use Cases. Einziger Einstiegspunkt für eingehende Adapter (GUI, CLI, ...).
module drummachine.application.drum_machine_service;

import std.ascii : isAlphaNum;
import drummachine.domain.model;
import drummachine.domain.sequencer;
import drummachine.application.errors;
import drummachine.application.ports;
import drummachine.application.pattern_text;

string sanitizeName(string s)
{
    string o;
    foreach (c; s)
        if (isAlphaNum(c) || c == '-' || c == '_')
            o ~= c;
    return o;
}

final class DrumMachineService
{
    private Pattern pattern;
    private Mixer mixer;
    private Sequencer sequencer;
    private IPatternRepository repo;
    private IWavExporter wav;
    private IAudioOutput audio;

    this(Pattern pattern, Mixer mixer, Sequencer sequencer,
            IPatternRepository repo, IWavExporter wav, IAudioOutput audio)
    {
        this.pattern = pattern;
        this.mixer = mixer;
        this.sequencer = sequencer;
        this.repo = repo;
        this.wav = wav;
        this.audio = audio;
    }

    bool startAudio() { return audio.start(sequencer); }

    // ---- Transport ----
    void play() { sequencer.play(); }
    void stop() { sequencer.stop(); }
    void setBpm(int v) { sequencer.setBpm(v); }
    int bpm() { return sequencer.bpm; }
    int currentStep() { return sequencer.currentStep; }

    // ---- Raster ----
    bool step(int track, int step) { return pattern.isSet(track, step); }
    void setStep(int track, int step, bool on) { pattern.set(track, step, on); }
    void clear() { pattern.clear(); }

    // ---- Mixer ----
    int volume(int track) { return mixer.volume(track); }
    void setVolume(int track, int v) { mixer.setVolume(track, v); }
    bool isMuted(int track) { return mixer.isMuted(track); }
    void setMuted(int track, bool m) { mixer.setMuted(track, m); }

    // ---- Pattern als Wert ----
    PatternData snapshot()
    {
        PatternData d;
        d.bpm = sequencer.bpm;
        foreach (t; 0 .. TRACKS)
            foreach (s; 0 .. STEPS)
                d.cells[t][s] = pattern.isSet(t, s);
        return d;
    }

    void apply(in PatternData d)
    {
        setBpm(d.bpm);
        foreach (t; 0 .. TRACKS)
            foreach (s; 0 .. STEPS)
                pattern.set(t, s, d.cells[t][s]);
    }

    // ---- Verwalten ----
    string[] listPatterns() { return repo.list(); }

    string savePattern(string name)
    {
        auto n = requireName(name);
        repo.save(n, snapshot());
        return n;
    }

    PatternData loadPattern(string name)
    {
        auto n = requireName(name);
        if (!repo.exists(n))
            throw new DrumMachineException("Pattern nicht gefunden: " ~ n);
        auto d = repo.load(n);
        apply(d);
        return d;
    }

    void deletePattern(string name)
    {
        auto n = requireName(name);
        if (!repo.exists(n))
            throw new DrumMachineException("Pattern nicht gefunden: " ~ n);
        repo.remove(n);
    }

    // ---- Ausgeben ----
    string patternText() { return toText(snapshot()); }

    PatternData applyText(string text)
    {
        auto d = fromText(text);
        apply(d);
        return d;
    }

    /// Rendert das Pattern und schreibt es über den WAV-Port; liefert den Pfad.
    string exportWav(string name, int loops = 4)
    {
        auto n = sanitizeName(name);
        if (n.length == 0)
            n = "pattern";
        auto samples = renderOffline(pattern, mixer, sequencer.bpm, loops);
        return wav.write(n, samples, SAMPLE_RATE);
    }

    private string requireName(string name)
    {
        auto n = sanitizeName(name);
        if (n.length == 0)
            throw new DrumMachineException(
                    "Ungültiger Name (erlaubt: Buchstaben, Ziffern, - und _)");
        return n;
    }
}
