/// Lautstärke (0..100) und Mute pro Spur (thread-sicher).
module uim.drummachine.domain.entities.mixer;

import core.atomic : atomicLoad, atomicStore;
import uim.drummachine.domain.types.limits : TRACKS;

/// Standard-Lautstärken (0..100) der Spuren.
immutable int[TRACKS] defaultVolumes = [80, 80, 60, 70, 60, 70, 60, 50];

final class Mixer
{
    private shared int[TRACKS] vol = defaultVolumes;
    private shared int[TRACKS] muted;

nothrow @nogc:

    int volume(int track) { return atomicLoad(vol[track]); }

    void setVolume(int track, int v)
    {
        atomicStore(vol[track], v < 0 ? 0 : (v > 100 ? 100 : v));
    }

    bool isMuted(int track) { return atomicLoad(muted[track]) != 0; }

    void setMuted(int track, bool m) { atomicStore(muted[track], m ? 1 : 0); }

    /// Verstärkungsfaktor 0..1 (0 bei Mute)
    float gain(int track) { return isMuted(track) ? 0.0f : volume(track) / 100.0f; }
}
