/// Sequencer: erzeugt Audio-Samples aus Pattern und Mixer (ohne Audio-Gerät).
module uim.drummachine.domain.entities.sequencer;

import core.atomic : atomicExchange, atomicLoad, atomicStore;
import uim.drummachine.domain.entities.mixer : Mixer;
import uim.drummachine.domain.entities.pattern : Pattern;
import uim.drummachine.domain.services.synth;
import uim.drummachine.domain.types.limits;

final class Sequencer
{
    private Pattern pattern;
    private Mixer mixer;

    // Transportzustand (Server-/MIDI-Thread schreiben, Audio-Thread liest)
    private shared int _playing = 0;
    private shared int _recording = 0;
    private shared int _bpm = DEFAULT_BPM;
    private shared int _currentStep = -1;

    // Live-Anschläge (z. B. MIDI): Velocity 1..127 pro Spur, 0 = nichts anstehend
    private shared int[TRACKS] pendingVel;

    // nur vom Audio-Thread benutzt
    private Voice[TRACKS] voices;
    private int stepIdx = -1;
    private double samplesLeft = 0; // Bruchteile bleiben erhalten, damit das Tempo exakt ist
    private uint rng = 22_222;

    /// Längster Abschnitt, der ohne Blick auf Live-Anschläge und Mixer gerechnet wird
    /// (knapp 1,5 ms).
    private enum BLOCK = 64;

    this(Pattern pattern, Mixer mixer)
    {
        this.pattern = pattern;
        this.mixer = mixer;
    }

nothrow @nogc:

    void play() { atomicStore(_playing, 1); }
    void stop() { atomicStore(_playing, 0); }
    bool isPlaying() { return atomicLoad(_playing) != 0; }

    /// Aufnahme: Live-Anschläge werden während der Wiedergabe ins Raster geschrieben.
    void setRecording(bool on) { atomicStore(_recording, on ? 1 : 0); }
    bool isRecording() { return atomicLoad(_recording) != 0; }

    void setBpm(int v) { atomicStore(_bpm, clampBpm(v)); }
    int bpm() { return atomicLoad(_bpm); }

    /// aktueller Step (0..STEPS-1) oder -1 wenn gestoppt
    int currentStep() { return atomicLoad(_currentStep); }

    /// Spielt Spur `track` sofort an (thread-sicher). `velocity` 1..127.
    void trigger(int track, int velocity)
    {
        if (track < 0 || track >= TRACKS)
            return;
        atomicStore(pendingVel[track], velocity < 1 ? 1 : (velocity > 127 ? 127 : velocity));
    }

    /// Länge eines Steps (16tel-Note) in Samples.
    static double samplesPerStep(int bpm) { return SAMPLE_RATE * 60.0 / bpm / 4.0; }

    /// Füllt `buf` mit Mono-Samples (-1..1). Wird vom Audio-Thread aufgerufen.
    /// Rechnet abschnittsweise bis zum nächsten Step, höchstens aber BLOCK Samples.
    void render(float[] buf)
    {
        while (buf.length)
        {
            size_t n = buf.length < BLOCK ? buf.length : BLOCK;
            immutable playing = isPlaying();
            if (playing)
            {
                if (samplesLeft <= 0)
                    nextStep();
                if (samplesLeft < n)
                {
                    immutable whole = cast(size_t) samplesLeft;
                    n = whole < samplesLeft ? whole + 1 : whole; // aufrunden
                }
            }
            else
            {
                stepIdx = -1;
                samplesLeft = 0;
                atomicStore(_currentStep, -1);
            }

            startLiveHits(playing);
            mix(buf[0 .. n]);
            if (playing)
                samplesLeft -= n;
            buf = buf[n .. $];
        }
    }

    private void nextStep()
    {
        stepIdx = (stepIdx + 1) % STEPS;
        atomicStore(_currentStep, stepIdx);
        foreach (t; 0 .. TRACKS)
            if (pattern.isSet(t, stepIdx))
                voices[t] = startVoice(pattern.instrument(t));
        samplesLeft += samplesPerStep(bpm);
    }

    private void startLiveHits(bool playing)
    {
        foreach (t; 0 .. TRACKS)
        {
            if (atomicLoad(pendingVel[t]) == 0)
                continue;
            immutable vel = atomicExchange(&pendingVel[t], 0);
            voices[t] = startVoice(pattern.instrument(t), vel / 127.0f);
            if (playing && isRecording())
            {
                // auf den nächstgelegenen Step quantisieren
                immutable late = samplesLeft < samplesPerStep(bpm) / 2;
                pattern.set(t, late ? (stepIdx + 1) % STEPS : stepIdx, true);
            }
        }
    }

    private void mix(float[] block)
    {
        block[] = 0;
        foreach (t; 0 .. TRACKS)
            if (voices[t].active)
                addVoice(voices[t], rng, block, mixer.gain(t) * 0.45f);
        foreach (ref x; block)
            x = x > 1 ? 1 : (x < -1 ? -1 : x);
    }
}

/// Rendert das Pattern offline (für den Export): `loops` Durchläufe plus Ausklang.
float[] renderOffline(Pattern pattern, Mixer mixer, int bpm, int loops)
{
    auto seq = new Sequencer(pattern, mixer);
    seq.setBpm(bpm);
    immutable seqLen = cast(size_t)(Sequencer.samplesPerStep(seq.bpm) * STEPS * loops);
    auto buf = new float[seqLen + cast(size_t)(SAMPLE_RATE * VOICE_SECONDS)];
    seq.play();
    seq.render(buf[0 .. seqLen]);
    seq.stop();
    seq.render(buf[seqLen .. $]);
    return buf;
}
