/// Outbound-Adapter: Audio-Ausgabe über SDL2.
module drummachine.adapters.outbound.sdl_audio_output;

import bindbc.sdl;
import drummachine.application.ports;
import drummachine.domain.model : SAMPLE_RATE;
import drummachine.domain.sequencer : Sequencer;

private __gshared Sequencer gSource;
private __gshared SDL_AudioDeviceID gDevice;

private extern (C) void audioCallback(void* userdata, ubyte* stream, int len) nothrow
{
    auto samples = (cast(float*) stream)[0 .. len / cast(int) float.sizeof];
    if (gSource is null)
    {
        samples[] = 0;
        return;
    }
    gSource.render(samples);
}

final class SdlAudioOutput : IAudioOutput
{
    bool start(Sequencer source)
    {
        if (loadSDL() == SDLSupport.noLibrary || SDL_Init(SDL_INIT_AUDIO) != 0)
            return false;
        gSource = source;

        SDL_AudioSpec want, have;
        want.freq = SAMPLE_RATE;
        want.format = AUDIO_F32SYS;
        want.channels = 1;
        want.samples = 512;
        want.callback = &audioCallback;
        gDevice = SDL_OpenAudioDevice(null, 0, &want, &have, 0);
        if (gDevice == 0)
            return false;
        SDL_PauseAudioDevice(gDevice, 0);
        return true;
    }
}
