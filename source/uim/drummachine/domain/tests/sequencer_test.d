module uim.drummachine.domain.tests.sequencer_test;

version (unittest):

import std.algorithm : all, map, maxElement;
import std.math : abs, isClose;
import uim.drummachine.domain.entities.mixer;
import uim.drummachine.domain.entities.pattern;
import uim.drummachine.domain.entities.sequencer;
import uim.drummachine.domain.services.synth;
import uim.drummachine.domain.types.instruments;
import uim.drummachine.domain.types.limits;

private float peak(const float[] buf) { return buf.map!(x => abs(x)).maxElement; }

unittest // Sequencer liefert Audio, Mute macht still
{
    auto p = new Pattern;
    auto m = new Mixer;
    p.set(0, 0, true);
    auto seq = new Sequencer(p, m);
    seq.play();
    float[2000] buf;
    seq.render(buf[]);
    assert(peak(buf[]) > 0.01f);

    m.setMuted(0, true);
    auto muted = new Sequencer(p, m);
    muted.play();
    muted.render(buf[]);
    assert(buf[].all!(x => x == 0));
}

unittest // Steps beginnen auf das Sample genau, unabhängig von der Puffergröße
{
    foreach (bpm; [60, 133, 200])
        foreach (chunk; [1, 512, 1000])
        {
            auto seq = new Sequencer(new Pattern, new Mixer);
            seq.setBpm(bpm);
            seq.play();
            auto buf = new float[chunk];
            // Drei Takte, damit sich ein Rundungsfehler je Step aufsummieren würde
            immutable steps = 3 * STEPS;
            immutable total = cast(int)(Sequencer.samplesPerStep(bpm) * steps);
            int done;
            while (done < total)
            {
                immutable n = total - done < chunk ? total - done : chunk;
                seq.render(buf[0 .. n]);
                done += n;
            }
            assert(seq.currentStep == STEPS - 1);
            seq.render(buf[0 .. 1]); // höchstens ein Sample Aufrundung
            seq.render(buf[0 .. 1]);
            assert(seq.currentStep == 0);
        }
}

unittest // Stopp setzt auf Anfang zurück
{
    auto seq = new Sequencer(new Pattern, new Mixer);
    float[1] one;
    seq.play();
    seq.render(one[]);
    assert(seq.currentStep == 0);
    seq.stop();
    seq.render(one[]);
    assert(seq.currentStep == -1);
}

unittest // Aufnahme: früher Anschlag landet auf dem laufenden, später auf dem nächsten Step
{
    auto p = new Pattern;
    auto seq = new Sequencer(p, new Mixer);
    seq.setRecording(true);
    seq.play();
    float[10] buf;
    seq.render(buf[]);
    seq.trigger(5, 100);
    seq.render(buf[]);
    assert(p.isSet(5, 0) && !p.isSet(5, 1));

    auto rest = new float[cast(size_t)(Sequencer.samplesPerStep(DEFAULT_BPM) * 0.7)];
    seq.render(rest);
    seq.trigger(6, 100);
    seq.render(buf[]);
    assert(p.isSet(6, 1) && !p.isSet(6, 0));
}

unittest // Jede Stimme ist zu hören und beim Abschalten schon unhörbar leise
{
    foreach (i; 0 .. INSTRUMENTS)
    {
        auto v = startVoice(i);
        uint rng = 1;
        float[] samples;
        while (v.active)
            samples ~= renderVoice(v, rng);
        assert(peak(samples) > 0.05f, instrumentNames[i]);
        assert(samples.length < SAMPLE_RATE * VOICE_SECONDS * 1.01, instrumentNames[i]);
        // Crash und Kick-808 klingen länger als zwei Sekunden und wurden schon immer dort begrenzt.
        if (samples.length < SAMPLE_RATE * VOICE_SECONDS * 0.95)
            assert(peak(samples[$ - 50 .. $]) < 1e-4f, instrumentNames[i]);
    }
}

unittest // Export: Länge aus Tempo und Durchläufen plus Ausklang
{
    auto p = new Pattern;
    p.set(0, 0, true);
    immutable samples = renderOffline(p, new Mixer, 120, 2).length;
    assert(isClose(samples / cast(double) SAMPLE_RATE, 2 * 2.0 + VOICE_SECONDS, 1e-4));
}
