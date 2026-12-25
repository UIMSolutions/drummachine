/// Domäne: Sequencer. Erzeugt Audio-Samples aus Pattern + Mixer (ohne Audio-Gerät).
module drummachine.domain.sequencer;

import core.atomic;
import drummachine.domain.model;
import drummachine.domain.synth;

final class Sequencer
{
    private Pattern pattern;
    private Mixer mixer;

    // Transportzustand (GUI-/MIDI-Thread schreiben, Audio-Thread liest)
    private shared int _playing = 0;
    private shared int _recording = 0;
    private shared int _bpm = DEFAULT_BPM;
    private shared int _currentStep = -1;

    // Live-Anschläge (z. B. MIDI): Velocity 1..127 pro Spur, 0 = nichts anstehend
    private shared int[TRACKS] pendingVel;

    // nur vom Audio-Thread benutzt
    private Voice[TRACKS] voices;
    private int stepIdx = -1;
    private int samplesLeft = 0;
    private uint rng = 22_222;

    this(Pattern pattern, Mixer mixer)
    {
        this.pattern = pattern;
        this.mixer = mixer;
    }

    void play() nothrow @nogc { atomicStore(_playing, 1); }
    void stop() nothrow @nogc { atomicStore(_playing, 0); }
    bool isPlaying() nothrow @nogc { return atomicLoad(_playing) != 0; }

    /// Aufnahme: Live-Anschläge werden während der Wiedergabe ins Raster geschrieben.
    void setRecording(bool on) nothrow @nogc { atomicStore(_recording, on ? 1 : 0); }
    bool isRecording() nothrow @nogc { return atomicLoad(_recording) != 0; }

    void setBpm(int v) nothrow @nogc
    {
        atomicStore(_bpm, v < MIN_BPM ? MIN_BPM : (v > MAX_BPM ? MAX_BPM : v));
    }

    int bpm() nothrow @nogc { return atomicLoad(_bpm); }

    /// aktueller Step (0..STEPS-1) oder -1 wenn gestoppt
    int currentStep() nothrow @nogc { return atomicLoad(_currentStep); }

    /// Spielt Spur `track` sofort an (thread-sicher). `velocity` 1..127.
    void trigger(int track, int velocity) nothrow @nogc
    {
        if (track < 0 || track >= TRACKS)
            return;
        atomicStore(pendingVel[track], velocity < 1 ? 1 : (velocity > 127 ? 127 : velocity));
    }

    private int samplesPerStep() nothrow @nogc
    {
        // 16tel-Noten
        return cast(int)(SAMPLE_RATE * 60.0 / atomicLoad(_bpm) / 4.0);
    }

    /// Füllt `buf` mit Mono-Samples (-1..1). Wird vom Audio-Thread aufgerufen.
    void render(float[] buf) nothrow @nogc
    {
        foreach (ref sample; buf)
        {
            immutable playing = atomicLoad(_playing) != 0;
            if (playing)
            {
                if (samplesLeft <= 0)
                {
                    stepIdx = (stepIdx + 1) % STEPS;
                    atomicStore(_currentStep, stepIdx);
                    foreach (t; 0 .. TRACKS)
                        if (pattern.isSet(t, stepIdx))
                            voices[t] = startVoice(pattern.instrument(t));
                    samplesLeft += samplesPerStep();
                }
                samplesLeft--;
            }
            else
            {
                stepIdx = -1;
                samplesLeft = 0;
                atomicStore(_currentStep, -1);
            }

            // Live-Anschläge
            foreach (t; 0 .. TRACKS)
            {
                immutable vel = atomicExchange(&pendingVel[t], 0);
                if (vel == 0)
                    continue;
                voices[t] = startVoice(pattern.instrument(t), vel / 127.0f);
                if (playing && stepIdx >= 0 && atomicLoad(_recording))
                {
                    // auf den nächstgelegenen Step quantisieren
                    int target = stepIdx;
                    if (samplesLeft < samplesPerStep() / 2)
                        target = (stepIdx + 1) % STEPS;
                    pattern.set(t, target, true);
                }
            }

            float mix = 0;
            foreach (t; 0 .. TRACKS)
                if (voices[t].active)
                    mix += renderVoice(voices[t], rng) * mixer.gain(t);
            mix *= 0.45f;
            sample = mix > 1 ? 1 : (mix < -1 ? -1 : mix);
        }
    }
}

/// Rendert das Pattern offline (für den Export): `loops` Durchläufe + 2 s Ausklang.
float[] renderOffline(Pattern pattern, Mixer mixer, int bpm, int loops)
{
    auto seq = new Sequencer(pattern, mixer);
    seq.setBpm(bpm);
    immutable spStep = cast(int)(SAMPLE_RATE * 60.0 / seq.bpm / 4.0);
    immutable seqLen = spStep * STEPS * loops;
    auto buf = new float[seqLen + cast(int)(SAMPLE_RATE * VOICE_SECONDS)];
    seq.play();
    seq.render(buf[0 .. seqLen]);
    seq.stop();
    seq.render(buf[seqLen .. $]);
    return buf;
}
