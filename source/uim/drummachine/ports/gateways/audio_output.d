/// Ausgehender Port: Audio-Ausgabegerät.
module uim.drummachine.ports.gateways.audio_output;

/// Füllt einen Mono-Puffer mit Samples (-1..1). Läuft im Audio-Thread.
alias RenderCallback = void delegate(float[] buffer) nothrow @nogc;

interface IAudioOutput
{
    /// Öffnet das Gerät und fordert ab jetzt laufend Samples an; false, wenn es keinen Ton gibt.
    bool start(int sampleRate, RenderCallback render);
    void stop();
}
