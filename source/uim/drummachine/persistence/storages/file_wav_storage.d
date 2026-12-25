/// WAV-Dateien in einem Verzeichnis ablegen.
module uim.drummachine.persistence.storages.file_wav_storage;

import std.path : buildPath;
import uim.drummachine.persistence.storages.atomic_file : replaceFile;
import uim.drummachine.ports.storages.wav_storage : IWavStorage;

final class FileWavStorage : IWavStorage
{
    private string directory;

    this(string directory) { this.directory = directory; }

    string write(string name, const(ubyte)[] wav)
    {
        immutable path = buildPath(directory, name ~ ".wav");
        replaceFile(path, wav);
        return path;
    }
}
