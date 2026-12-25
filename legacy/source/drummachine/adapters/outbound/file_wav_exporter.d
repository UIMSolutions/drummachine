/// Outbound-Adapter: schreibt Samples als WAV-Datei (mono, 16 Bit).
module drummachine.adapters.outbound.file_wav_exporter;

import std.stdio : File;
import std.file : mkdirRecurse;
import std.path : buildPath;
import std.bitmanip : nativeToLittleEndian;
import drummachine.application.ports;

final class FileWavExporter : IWavExporter
{
    private string dir;

    this(string dir = "patterns")
    {
        this.dir = dir;
    }

    string write(string name, const(float)[] samples, int sampleRate)
    {
        mkdirRecurse(dir);
        auto path = buildPath(dir, name ~ ".wav");

        ubyte[] pcm;
        pcm.reserve(samples.length * 2);
        foreach (x; samples)
        {
            float c = x > 1 ? 1 : (x < -1 ? -1 : x);
            short sm = cast(short)(c * 32767);
            pcm ~= nativeToLittleEndian(sm)[];
        }

        ubyte[] h;
        h ~= cast(const(ubyte)[]) "RIFF";
        h ~= nativeToLittleEndian(cast(uint)(36 + pcm.length))[];
        h ~= cast(const(ubyte)[]) "WAVEfmt ";
        h ~= nativeToLittleEndian(cast(uint) 16)[];
        h ~= nativeToLittleEndian(cast(ushort) 1)[]; // PCM
        h ~= nativeToLittleEndian(cast(ushort) 1)[]; // mono
        h ~= nativeToLittleEndian(cast(uint) sampleRate)[];
        h ~= nativeToLittleEndian(cast(uint)(sampleRate * 2))[];
        h ~= nativeToLittleEndian(cast(ushort) 2)[];
        h ~= nativeToLittleEndian(cast(ushort) 16)[];
        h ~= cast(const(ubyte)[]) "data";
        h ~= nativeToLittleEndian(cast(uint) pcm.length)[];

        auto f = File(path, "wb");
        f.rawWrite(h);
        f.rawWrite(pcm);
        f.close();
        return path;
    }
}
