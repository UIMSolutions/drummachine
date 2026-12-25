/// Audioausgabe über SDL2 (mono, float).
module uim.drummachine.infrastructure.clients.sdl_audio_output;

import bindbc.sdl;
import uim.drummachine.ports.gateways.audio_output;

final class SdlAudioOutput : IAudioOutput
{
    private SDL_AudioDeviceID device;
    private RenderCallback render;

    /// Ohne Tongerät läuft ein stummer Ersatz als Taktgeber, damit der Step-Zeiger
    /// weiterläuft. Das Ergebnis ist trotzdem false: Es ist nichts zu hören.
    bool start(int sampleRate, RenderCallback render)
    {
        this.render = render;
        if (loadSDL() == SDLSupport.noLibrary)
            return false;
        if (SDL_AudioInit(null) == 0 && open(sampleRate))
            return true;
        SDL_AudioQuit();
        if (SDL_AudioInit("dummy") == 0)
            open(sampleRate);
        return false;
    }

    void stop()
    {
        if (device == 0)
            return;
        SDL_CloseAudioDevice(device); // wartet, bis der letzte Callback beendet ist
        device = 0;
        SDL_AudioQuit();
    }

    private bool open(int sampleRate)
    {
        SDL_AudioSpec want, have;
        want.freq = sampleRate;
        want.format = AUDIO_F32SYS;
        want.channels = 1;
        want.samples = 512;
        want.callback = &callback;
        want.userdata = cast(void*) this;
        device = SDL_OpenAudioDevice(null, 0, &want, &have, 0); // 0 = genau wie angefordert
        if (device == 0)
            return false;
        SDL_PauseAudioDevice(device, 0);
        return true;
    }

    private extern (C) static void callback(void* self, ubyte* stream, int len) nothrow
    {
        (cast(SdlAudioOutput) self).render((cast(float*) stream)[0 .. len / float.sizeof]);
    }
}
