module uim.drummachine.application.tests.control_drum_machine_test;

version (unittest):

import std.exception : collectException;
import std.string : indexOf;
import uim.drummachine.application.dtos.settings;
import uim.drummachine.application.services.wav_encoder;
import uim.drummachine.application.tests.fakes : Fixture;
import uim.drummachine.application.usecases.control_drum_machine;
import uim.drummachine.domain.exceptions.drum_machine_exception;
import uim.drummachine.domain.types.instruments;
import uim.drummachine.domain.types.limits;
import uim.drummachine.ports.gateways.midi_input;

unittest // Einstellungen: laden übernimmt Mixer und MIDI, speichern sammelt den Zustand ein
{
    Settings stored;
    stored.language = "de";
    stored.midiBaseNote = 60;
    stored.volumes[2] = 10;
    stored.muted[5] = true;
    auto f = Fixture.create(stored);

    auto s = f.machine.state();
    assert(s.midiBaseNote == 60 && s.tracks[2].volume == 10 && s.tracks[5].muted);

    f.machine.setVolume(0, 33);
    f.machine.setLanguage("ja");
    assert(f.settings.saves == 1);
    assert(f.settings.stored.language == "ja" && f.settings.stored.volumes[0] == 33);
    assert(f.settings.stored.muted[5]);

    f.machine.setWindowSize(1400, 900);
    f.machine.setWindowSize(1, 1); // minimiert: nicht merken
    f.machine.shutdown();
    assert(f.settings.stored.windowWidth == 1400 && f.settings.stored.windowHeight == 900);
}

unittest // speichern, leeren, laden, löschen
{
    auto f = Fixture.create;
    f.machine.setStep(0, 0, true);
    f.machine.setBpm(140);
    f.machine.setInstrument(2, instrumentIndex("Crash"));
    assert(f.machine.savePattern("my pattern!") == "mypattern");
    assert(f.machine.listPatterns() == ["mypattern"]);
    assert(f.settings.stored.lastPattern == "mypattern");

    f.machine.clear();
    f.machine.setInstrument(2, 0);
    assert(f.machine.state().tracks[0].steps == "................");

    f.machine.loadPattern("mypattern");
    const s = f.machine.state();
    assert(s.tracks[0].steps == "x..............." && s.bpm == 140);
    assert(s.tracks[2].instrument == instrumentIndex("Crash"));
    assert(f.machine.patternText().indexOf("Crash=") >= 0);

    f.machine.deletePattern("mypattern");
    assert(f.machine.listPatterns().length == 0);
}

unittest // Fehler tragen Codes (für übersetzte Meldungen); falsche Angaben ändern nichts
{
    auto f = Fixture.create;
    void fails(ErrorCode code, void delegate() action)
    {
        auto e = collectException!DrumMachineException(action());
        assert(e !is null && e.code == code);
    }

    fails(ErrorCode.patternNotFound, { f.machine.loadPattern("nope"); });
    fails(ErrorCode.patternNotFound, { f.machine.deletePattern("nope"); });
    fails(ErrorCode.invalidName, { f.machine.savePattern("../"); });
    fails(ErrorCode.unknownInstrument, { f.machine.setInstrument(0, INSTRUMENTS); });
    foreach (track; [-1, TRACKS])
    {
        fails(ErrorCode.invalidParameter, { f.machine.setStep(track, 0, true); });
        fails(ErrorCode.invalidParameter, { f.machine.setVolume(track, 1); });
        fails(ErrorCode.invalidParameter, { f.machine.setMuted(track, true); });
        fails(ErrorCode.invalidParameter, { f.machine.trigger(track); });
    }
    fails(ErrorCode.invalidParameter, { f.machine.setStep(0, STEPS, true); });
}

unittest // MIDI: Note spielt Spur an, CC regelt Lautstärke, Start/Stop
{
    auto f = Fixture.create;
    assert(f.render() == 0); // gestoppt, leeres Raster: still

    f.midi.sink(MidiEvent(MidiEvent.Kind.noteOn, 9, DEFAULT_MIDI_BASE_NOTE, 120));
    assert(f.render() > 0.01f);
    assert(f.machine.state().tracks[0].hits == 1 && f.machine.state().midiEvents == 1);

    // Velocity 0 und Noten außerhalb der Spuren zählen als Ereignis, spielen aber nichts
    f.midi.sink(MidiEvent(MidiEvent.Kind.noteOn, 9, DEFAULT_MIDI_BASE_NOTE + 1, 0));
    f.midi.sink(MidiEvent(MidiEvent.Kind.noteOn, 9, DEFAULT_MIDI_BASE_NOTE + TRACKS, 100));
    f.midi.sink(MidiEvent(MidiEvent.Kind.noteOn, 9, DEFAULT_MIDI_BASE_NOTE - 1, 100));
    foreach (t; 1 .. TRACKS)
        assert(f.machine.state().tracks[t].hits == 0);

    f.midi.sink(MidiEvent(MidiEvent.Kind.controller, 0, MIDI_VOLUME_CC_BASE + 3, 0));
    assert(f.machine.state().tracks[3].volume == 0);
    f.midi.sink(MidiEvent(MidiEvent.Kind.controller, 0, MIDI_VOLUME_CC_BASE + 3, 127));
    assert(f.machine.state().tracks[3].volume == 100);

    f.midi.sink(MidiEvent(MidiEvent.Kind.start));
    f.render(1);
    assert(f.machine.state().step == 0 && f.machine.state().playing);
    f.midi.sink(MidiEvent(MidiEvent.Kind.stop));
    f.render(1);
    assert(f.machine.state().step == -1);
}

unittest // WAV: Datei über den Port, gültiger Kopf
{
    auto f = Fixture.create;
    f.machine.setStep(0, 0, true);
    assert(f.machine.exportWav("", 1) == "pattern.wav");
    assert(f.machine.exportWav("../a b", 1) == "ab.wav");
    auto wav = cast(const(char)[]) f.wav.last;
    assert(wav[0 .. 4] == "RIFF" && wav[8 .. 16] == "WAVEfmt " && wav[36 .. 40] == "data");
    assert(*cast(const uint*)&wav[40] == wav.length - WAV_HEADER_SIZE);
    assert(*cast(const uint*)&wav[4] == wav.length - 8);

    auto clipped = encodeWav([2.0f, -2.0f, 0.0f], 44_100);
    assert(clipped[WAV_HEADER_SIZE .. $] == [0xFF, 0x7F, 0x01, 0x80, 0, 0]);
}
