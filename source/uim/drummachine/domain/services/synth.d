/// Klangsynthese der einzelnen Drum-Stimmen (reine DSP, kein I/O).
module uim.drummachine.domain.services.synth;

import std.math : exp, sin, tanh, PI;
import uim.drummachine.domain.types.instruments : INSTRUMENTS;
import uim.drummachine.domain.types.limits : SAMPLE_RATE;

/// Maximale Klingdauer einer Stimme in Sekunden.
enum VOICE_SECONDS = 2.0f;

/// Abklingrate der langsamsten Hüllkurve je Instrument, passend zu `renderVoice`.
private immutable float[INSTRUMENTS] decayRates = [
    7, 18, 55, 22, 9, 9, 90, 12, 2.8, 32, 11, 7, 60, 30, 2.2, 14
];

/// Klingdauer je Instrument: Unter -100 dB ist nichts mehr zu hören, die Stimme endet dort.
/// Das spart den Großteil der Rechenzeit, denn die meisten Klänge sind nach 0,1 bis 1 s still.
private immutable float[INSTRUMENTS] voiceSeconds = () {
    enum silence = 11.6f; // -ln(1e-5) = 11,5, plus Reserve für den weichen Einsatz
    float[INSTRUMENTS] r;
    foreach (i, rate; decayRates)
        r[i] = silence / rate < VOICE_SECONDS ? silence / rate : VOICE_SECONDS;
    return r;
}();

struct Voice
{
    bool active;
    int instrument;
    float gain = 1;
    float t = 0;
    float phase = 0;
    float prevNoise = 0;
    float phase2 = 0;
}

/// Startet eine Stimme für `instrument` mit Lautstärke `gain` (0..1, z. B. MIDI-Velocity).
Voice startVoice(int instrument, float gain = 1.0f) nothrow @nogc
{
    Voice v;
    v.active = true;
    v.instrument = instrument;
    v.gain = gain;
    return v;
}

float noise(ref uint rng) nothrow @nogc
{
    rng ^= rng << 13;
    rng ^= rng >> 17;
    rng ^= rng << 5;
    return (cast(float) rng / cast(float) uint.max) * 2.0f - 1.0f;
}

/// Hochpass-Rauschen (Differenz aufeinanderfolgender Rauschwerte).
private float hpNoise(ref Voice v, ref uint rng) nothrow @nogc
{
    float n = noise(rng);
    float d = n - v.prevNoise;
    v.prevNoise = n;
    return d;
}

/// Addiert die Stimme `v`, mit `gain` verstärkt, zu `block`.
void addVoice(ref Voice v, ref uint rng, float[] block, float gain) nothrow @nogc
{
    foreach (ref x; block)
    {
        if (!v.active)
            return;
        x += renderVoice(v, rng) * gain;
    }
}

/// Rendert einen Sample der Stimme `v` und schreitet sie voran.
float renderVoice(ref Voice v, ref uint rng) nothrow @nogc
{
    immutable dt = 1.0f / SAMPLE_RATE;
    immutable t = v.t;
    float s = 0;
    switch (v.instrument)
    {
    case 0: // Kick
        float f = 45.0f + 110.0f * exp(-t * 28.0f);
        v.phase += 2 * PI * f * dt;
        s = sin(v.phase) * exp(-t * 7.0f);
        break;
    case 1: // Snare
        v.phase += 2 * PI * 185.0f * dt;
        s = noise(rng) * exp(-t * 18.0f) * 0.7f + sin(v.phase) * exp(-t * 30.0f) * 0.4f;
        break;
    case 2: // Hi-Hat
        s = hpNoise(v, rng) * 0.5f * exp(-t * 55.0f);
        break;
    case 3: // Clap
        float burst = (t < 0.03f) ? ((cast(int)(t * 1000) % 10) < 6 ? 1.0f : 0.3f) : 1.0f;
        s = noise(rng) * burst * exp(-t * 22.0f) * 0.7f;
        break;
    case 4: // Open Hi-Hat
        s = hpNoise(v, rng) * 0.4f * exp(-t * 9.0f);
        break;
    case 5: // Tom
        float f2 = 90.0f + 70.0f * exp(-t * 20.0f);
        v.phase += 2 * PI * f2 * dt;
        s = sin(v.phase) * exp(-t * 9.0f);
        break;
    case 6: // Rimshot
        v.phase += 2 * PI * 1700.0f * dt;
        s = sin(v.phase) * exp(-t * 90.0f) * 0.6f + noise(rng) * exp(-t * 120.0f) * 0.3f;
        break;
    case 7: // Cowbell
        v.phase += 2 * PI * 540.0f * dt;
        v.phase2 += 2 * PI * 800.0f * dt;
        s = (sin(v.phase) + sin(v.phase2)) * 0.35f * exp(-t * 12.0f);
        break;
    case 8: // Kick-808: tief, lang, leicht angezerrt
        float f3 = 48.0f + 70.0f * exp(-t * 35.0f);
        v.phase += 2 * PI * f3 * dt;
        s = tanh(1.8f * sin(v.phase)) * exp(-t * 2.8f) * 0.85f;
        break;
    case 9: // Snare-Tight: kurz und hell
        v.phase += 2 * PI * 240.0f * dt;
        s = hpNoise(v, rng) * exp(-t * 32.0f) * 0.9f + sin(v.phase) * exp(-t * 45.0f) * 0.35f;
        break;
    case 10: // Tom-Hi
        float f4 = 180.0f + 90.0f * exp(-t * 20.0f);
        v.phase += 2 * PI * f4 * dt;
        s = sin(v.phase) * exp(-t * 11.0f) * 0.9f;
        break;
    case 11: // Tom-Lo
        float f5 = 65.0f + 45.0f * exp(-t * 20.0f);
        v.phase += 2 * PI * f5 * dt;
        s = sin(v.phase) * exp(-t * 7.0f);
        break;
    case 12: // Clave
        v.phase += 2 * PI * 2500.0f * dt;
        s = sin(v.phase) * exp(-t * 60.0f) * 0.6f;
        break;
    case 13: // Shaker: weicher Einsatz, kurzes Rauschen
        float env = (t < 0.02f) ? t / 0.02f : exp(-(t - 0.02f) * 30.0f);
        s = hpNoise(v, rng) * env * 0.35f;
        break;
    case 14: // Crash: langes, helles Rauschen
        s = hpNoise(v, rng) * exp(-t * 2.2f) * 0.35f;
        break;
    case 15: // Conga
        float f6 = 220.0f + 60.0f * exp(-t * 40.0f);
        v.phase += 2 * PI * f6 * dt;
        s = sin(v.phase) * exp(-t * 14.0f) * 0.8f;
        break;
    default:
        break;
    }
    v.t += dt;
    if (v.t > voiceSeconds[v.instrument])
        v.active = false;
    return s * v.gain;
}
