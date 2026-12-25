/// Verpackt Samples als WAV-Datei (mono, 16 Bit PCM).
module uim.drummachine.application.services.wav_encoder;

import std.bitmanip : nativeToLittleEndian;

enum WAV_HEADER_SIZE = 44;

immutable(ubyte)[] encodeWav(const(float)[] samples, int sampleRate) pure nothrow @safe
{
    enum ushort channels = 1, bytesPerSample = 2;
    immutable dataSize = cast(uint)(samples.length * bytesPerSample);
    auto wav = new ubyte[WAV_HEADER_SIZE + dataSize];
    size_t pos;

    void put(const(ubyte)[] bytes)
    {
        wav[pos .. pos + bytes.length] = bytes[];
        pos += bytes.length;
    }

    void tag(string s) { foreach (char c; s) wav[pos++] = c; }
    void u32(uint v) { put(nativeToLittleEndian(v)[]); }
    void u16(ushort v) { put(nativeToLittleEndian(v)[]); }

    tag("RIFF");
    u32(WAV_HEADER_SIZE - 8 + dataSize);
    tag("WAVEfmt ");
    u32(16);
    u16(1); // PCM
    u16(channels);
    u32(sampleRate);
    u32(sampleRate * channels * bytesPerSample);
    u16(channels * bytesPerSample);
    u16(8 * bytesPerSample);
    tag("data");
    u32(dataSize);
    foreach (x; samples)
    {
        immutable clipped = x > 1 ? 1 : (x < -1 ? -1 : x);
        put(nativeToLittleEndian(cast(short)(clipped * short.max))[]);
    }
    return (() @trusted => cast(immutable) wav)(); // einzige Referenz
}
