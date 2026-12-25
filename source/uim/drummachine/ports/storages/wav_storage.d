/// Ausgehender Port: fertige WAV-Dateien ablegen.
module uim.drummachine.ports.storages.wav_storage;

interface IWavStorage
{
    /// Schreibt die Datei und liefert den Zielpfad.
    string write(string name, const(ubyte)[] wav);
}
