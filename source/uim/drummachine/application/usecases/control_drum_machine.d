/// Use Cases der Drum Machine; einziger Einstiegspunkt für alle Oberflächen.
module uim.drummachine.application.usecases.control_drum_machine;

import core.atomic : atomicLoad, atomicOp, atomicStore;
import core.sync.mutex : Mutex;
import std.conv : to;
import uim.drummachine.application.dtos.machine_state;
import uim.drummachine.application.dtos.settings;
import uim.drummachine.application.services.wav_encoder : encodeWav;
import uim.drummachine.domain.entities.mixer : Mixer;
import uim.drummachine.domain.entities.pattern : Pattern;
import uim.drummachine.domain.entities.sequencer : renderOffline, Sequencer;
import uim.drummachine.domain.entities.stored_pattern : sanitizeName, StoredPattern;
import uim.drummachine.domain.exceptions.drum_machine_exception;
import uim.drummachine.domain.services.pattern_text : fromText, toText;
import uim.drummachine.domain.types.instruments : INSTRUMENTS;
import uim.drummachine.domain.types.limits;
import uim.drummachine.domain.types.pattern_data : PatternData;
import uim.drummachine.ports.gateways.audio_output : IAudioOutput;
import uim.drummachine.ports.gateways.midi_input;
import uim.drummachine.ports.repositories.pattern_repository : IPatternRepository;
import uim.drummachine.ports.repositories.settings_repository : ISettingsRepository;
import uim.drummachine.ports.storages.wav_storage : IWavStorage;
import uim.drummachine.ports.usecases.drum_machine : IDrumMachine;

/// CC 70..77 regeln die Lautstärke der Spuren 1..8.
enum MIDI_VOLUME_CC_BASE = 70;

final class ControlDrumMachine : IDrumMachine
{
    private Pattern pattern;
    private Mixer mixer;
    private Sequencer sequencer;
    private IPatternRepository patterns;
    private IWavStorage wavFiles;
    private IAudioOutput audio;
    private IMidiInput midi;
    private ISettingsRepository settingsStore;

    private Settings current; // Sprache, Fenster, letztes Pattern; der Rest liegt in Mixer & Co.
    private Mutex settingsLock; // Server- und Haupt-Thread speichern
    private bool audioAvailable, midiAvailable;
    private shared int baseNote = DEFAULT_MIDI_BASE_NOTE;
    private shared int midiEvents;
    private shared int[TRACKS] hits;

    this(IPatternRepository patterns, IWavStorage wavFiles, IAudioOutput audio, IMidiInput midi,
            ISettingsRepository settingsStore)
    {
        pattern = new Pattern;
        mixer = new Mixer;
        sequencer = new Sequencer(pattern, mixer);
        this.patterns = patterns;
        this.wavFiles = wavFiles;
        this.audio = audio;
        this.midi = midi;
        this.settingsStore = settingsStore;
        settingsLock = new Mutex;

        current = settingsStore.load();
        foreach (t; 0 .. TRACKS)
        {
            mixer.setVolume(t, current.volumes[t]);
            mixer.setMuted(t, current.muted[t]);
        }
        setMidiBaseNote(current.midiBaseNote);
    }

    /// Öffnet die Tonausgabe; false, wenn es keinen Ton gibt.
    bool startAudio()
    {
        return audioAvailable = audio.start(SAMPLE_RATE, &sequencer.render);
    }

    /// Öffnet den MIDI-Eingang; false, wenn er nicht verfügbar ist.
    bool startMidi()
    {
        return midiAvailable = midi.start(&onMidi);
    }

    void shutdown()
    {
        audio.stop();
        saveSettings();
    }

    // ---- Transport ----
    void play() { sequencer.play(); }
    void stop() { sequencer.stop(); }
    void setBpm(int bpm) { sequencer.setBpm(bpm); }
    void setRecording(bool on) { sequencer.setRecording(on); }

    // ---- Raster und Spuren ----
    void setStep(int track, int step, bool on)
    {
        requireTrack(track);
        if (step < 0 || step >= STEPS)
            throw new DrumMachineException(ErrorCode.invalidParameter, "step " ~ step.to!string);
        pattern.set(track, step, on);
    }

    void setInstrument(int track, int instrument)
    {
        requireTrack(track);
        if (instrument < 0 || instrument >= INSTRUMENTS)
            throw new DrumMachineException(ErrorCode.unknownInstrument, instrument.to!string);
        pattern.setInstrument(track, instrument);
    }

    void setVolume(int track, int volume)
    {
        requireTrack(track);
        mixer.setVolume(track, volume);
    }

    void setMuted(int track, bool muted)
    {
        requireTrack(track);
        mixer.setMuted(track, muted);
    }

    void clear() { pattern.clear(); }

    void trigger(int track, int velocity = 100)
    {
        requireTrack(track);
        sequencer.trigger(track, velocity);
        atomicOp!"+="(hits[track], 1);
    }

    MachineState state()
    {
        MachineState s;
        s.bpm = sequencer.bpm;
        s.playing = sequencer.isPlaying;
        s.recording = sequencer.isRecording;
        s.step = sequencer.currentStep;
        s.audioAvailable = audioAvailable;
        s.midiAvailable = midiAvailable;
        s.midiBaseNote = atomicLoad(baseNote);
        s.midiEvents = atomicLoad(midiEvents);
        s.tracks.length = TRACKS;
        foreach (t, ref track; s.tracks)
        {
            immutable i = cast(int) t;
            char[STEPS] steps;
            foreach (st, ref c; steps)
                c = pattern.isSet(i, cast(int) st) ? 'x' : '.';
            track = TrackState(pattern.instrument(i), steps[].idup, mixer.volume(i),
                    mixer.isMuted(i), atomicLoad(hits[i]));
        }
        return s;
    }

    PatternData snapshot()
    {
        PatternData d;
        d.bpm = sequencer.bpm;
        foreach (t; 0 .. TRACKS)
        {
            d.instruments[t] = pattern.instrument(t);
            foreach (s; 0 .. STEPS)
                d.cells[t][s] = pattern.isSet(t, s);
        }
        return d;
    }

    void apply(in PatternData data)
    {
        setBpm(data.bpm);
        foreach (t; 0 .. TRACKS)
        {
            pattern.setInstrument(t, data.instruments[t]);
            foreach (s; 0 .. STEPS)
                pattern.set(t, s, data.cells[t][s]);
        }
    }

    // ---- MIDI ----
    MidiSource[] midiSources() { return midi.sources(); }
    bool connectMidi(int client, int port) { return midi.connect(client, port); }
    bool disconnectMidi(int client, int port) { return midi.disconnect(client, port); }

    void setMidiBaseNote(int note)
    {
        atomicStore(baseNote, note < 0 ? 0 : (note > MAX_MIDI_BASE_NOTE ? MAX_MIDI_BASE_NOTE : note));
    }

    /// Läuft im MIDI-Thread; benutzt daher nur thread-sichere Teile.
    private void onMidi(MidiEvent e)
    {
        atomicOp!"+="(midiEvents, 1);
        final switch (e.kind)
        {
        case MidiEvent.Kind.noteOn:
            immutable track = e.data1 - atomicLoad(baseNote);
            if (e.data2 > 0 && track >= 0 && track < TRACKS) // Velocity 0 bedeutet Note-Off
                trigger(track, e.data2);
            break;
        case MidiEvent.Kind.noteOff:
            break; // Schlagzeugklänge klingen von selbst aus
        case MidiEvent.Kind.controller:
            immutable cc = e.data1 - MIDI_VOLUME_CC_BASE;
            if (cc >= 0 && cc < TRACKS)
                mixer.setVolume(cc, (e.data2 * 100 + 63) / 127);
            break;
        case MidiEvent.Kind.start:
        case MidiEvent.Kind.continue_:
            play();
            break;
        case MidiEvent.Kind.stop:
            stop();
            break;
        }
    }

    // ---- Patterns verwalten ----
    string[] listPatterns() { return patterns.names(); }

    string savePattern(string name)
    {
        immutable n = requireName(name);
        patterns.save(StoredPattern(n, snapshot()));
        rememberPattern(n);
        return n;
    }

    string loadPattern(string name)
    {
        immutable n = requireExisting(name);
        apply(patterns.getById(n).data);
        rememberPattern(n);
        return n;
    }

    string deletePattern(string name)
    {
        immutable n = requireExisting(name);
        patterns.remove(StoredPattern(n));
        return n;
    }

    // ---- Austauschen ----
    string patternText() { return toText(snapshot()); }
    void applyText(string text) { apply(fromText(text)); }

    immutable(ubyte)[] renderWav(int loops = 4)
    {
        return encodeWav(renderOffline(pattern, mixer, sequencer.bpm, loops), SAMPLE_RATE);
    }

    string exportWav(string name, int loops = 4)
    {
        immutable n = sanitizeName(name);
        return wavFiles.write(n.length ? n : "pattern", renderWav(loops));
    }

    // ---- Einstellungen ----
    Settings settings()
    {
        synchronized (settingsLock)
            return collectSettings();
    }

    void setLanguage(string code)
    {
        synchronized (settingsLock)
            current.language = code;
        saveSettings();
    }

    void setWindowSize(int width, int height)
    {
        if (!isUsableWindowSize(width) || !isUsableWindowSize(height))
            return;
        synchronized (settingsLock)
        {
            current.windowWidth = width;
            current.windowHeight = height;
        }
    }

    void saveSettings()
    {
        synchronized (settingsLock)
            settingsStore.save(collectSettings());
    }

    private Settings collectSettings()
    {
        Settings s = current;
        s.midiBaseNote = atomicLoad(baseNote);
        foreach (t; 0 .. TRACKS)
        {
            s.volumes[t] = mixer.volume(t);
            s.muted[t] = mixer.isMuted(t);
        }
        return s;
    }

    private void rememberPattern(string name)
    {
        synchronized (settingsLock)
            current.lastPattern = name;
        saveSettings();
    }

    // ---- Prüfungen ----
    private static void requireTrack(int track)
    {
        if (track < 0 || track >= TRACKS)
            throw new DrumMachineException(ErrorCode.invalidParameter, "track " ~ track.to!string);
    }

    private static string requireName(string name)
    {
        immutable n = sanitizeName(name);
        if (n.length == 0)
            throw new DrumMachineException(ErrorCode.invalidName);
        return n;
    }

    private string requireExisting(string name)
    {
        immutable n = requireName(name);
        if (!patterns.exists(n))
            throw new DrumMachineException(ErrorCode.patternNotFound, n);
        return n;
    }
}
