/// Composition Root: verdrahtet Domäne, Application und Adapter.
module app;

import std.stdio : stderr;
import gtk.Main;
import drummachine.domain.model : Pattern, Mixer, defaultBeat;
import drummachine.domain.sequencer : Sequencer;
import drummachine.application.drum_machine_service : DrumMachineService;
import drummachine.adapters.inbound.gtk_view : DrumMachineView;
import drummachine.adapters.inbound.alsa_midi_input : AlsaMidiInput;
import drummachine.adapters.outbound.sdl_audio_output : SdlAudioOutput;
import drummachine.adapters.outbound.file_pattern_repository : FilePatternRepository;
import drummachine.adapters.outbound.file_wav_exporter : FileWavExporter;
import drummachine.adapters.outbound.file_settings_store : FileSettingsStore;

int main(string[] args)
{
    Main.init(args);

    // Domäne
    auto pattern = new Pattern();
    auto mixer = new Mixer();
    auto sequencer = new Sequencer(pattern, mixer);

    // Application + ausgehende Adapter
    auto service = new DrumMachineService(pattern, mixer, sequencer,
            new FilePatternRepository("patterns"),
            new FileWavExporter("patterns"),
            new SdlAudioOutput(),
            new AlsaMidiInput(),
            new FileSettingsStore());

    service.apply(defaultBeat());
    auto settings = service.loadSettings(); // Mixer, MIDI-Basisnote, Sprache, Fenster ...
    if (!service.startAudio())
        stderr.writeln("Audio could not be initialised (is SDL2 installed?)");

    // Eingehende Adapter: MIDI (Hintergrund-Thread) und GUI
    immutable midiOk = service.startMidi();
    if (!midiOk)
        stderr.writeln("MIDI input unavailable (ALSA sequencer/libasound missing?)");

    auto view = new DrumMachineView(service, settings);
    view.show(midiOk);
    Main.run();
    return 0;
}
