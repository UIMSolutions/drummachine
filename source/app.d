/// Composition Root: einzige Stelle, die konkrete Adapter kennt und verdrahtet.
module app;

import std.process : environment;
import std.stdio : stderr, stdout, writeln;
import vibe.core.log : logWarn;
import uim.drummachine.application.dtos.app_info : AppInfo;
import uim.drummachine.application.services.translation_service : TranslationService;
import uim.drummachine.application.usecases.control_drum_machine : ControlDrumMachine;
import uim.drummachine.domain.enumerations.language : Language;
import uim.drummachine.domain.types.pattern_data : defaultBeat;
import uim.drummachine.infrastructure.clients.alsa_midi_input : AlsaMidiInput;
import uim.drummachine.infrastructure.clients.sdl_audio_output : SdlAudioOutput;
import uim.drummachine.infrastructure.configuration.app_config;
import uim.drummachine.infrastructure.logging.setup : configureLogging;
import uim.drummachine.persistence.repositories.embedded_translation_repository;
import uim.drummachine.persistence.repositories.file_pattern_repository : FilePatternRepository;
import uim.drummachine.persistence.repositories.file_settings_repository : FileSettingsRepository;
import uim.drummachine.persistence.repositories.file_translation_repository;
import uim.drummachine.persistence.repositories.memory_pattern_repository : MemoryPatternRepository;
import uim.drummachine.persistence.storages.file_wav_storage : FileWavStorage;
import uim.drummachine.ports.repositories.pattern_repository : IPatternRepository;
import uim.drummachine.ports.services.translator : ITranslator;
import uim.drummachine.presentation.cli.options;
import uim.drummachine.presentation.http.web_server : WebServer;

int main(string[] args)
{
    try
        return run(args);
    catch (Exception e)
    {
        stderr.writeln(AppInfo.command, ": ", e.msg);
        return 1;
    }
}

private int run(string[] args)
{
    auto config = loadConfig("config/default.yaml", environment.toAA);
    immutable options = parseCommandLine(args, config);
    configureLogging(config.logLevel);

    auto translator = new TranslationService(new EmbeddedTranslationRepository,
            new FileTranslationRepository(config.translationsDir));
    immutable language = consoleLanguage(config.language);
    if (options.help)
    {
        writeln(helpText(translator, language));
        return 0;
    }
    if (options.showVersion)
    {
        writeln(versionText(translator, language));
        return 0;
    }

    immutable desktop = config.mode == RunMode.desktop
        || (config.mode == RunMode.auto_ && desktopAvailable);
    if (desktop && !desktopAvailable)
        throw new Exception(translator.text(language, "cli.noDesktop"));

    auto machine = createMachine(config);
    scope (exit)
        machine.shutdown();
    immutable query = options.languageGiven ? "?lang=" ~ language : "";
    return desktop ? runDesktop(machine, translator, config, query)
        : runServer(machine, translator, config, query, language);
}

private ControlDrumMachine createMachine(const AppConfig config)
{
    IPatternRepository patterns;
    final switch (config.storage)
    {
    case StorageKind.filesystem:
        patterns = new FilePatternRepository(config.patternsDir);
        break;
    case StorageKind.memory:
        patterns = new MemoryPatternRepository;
        break;
    }
    auto machine = new ControlDrumMachine(patterns, new FileWavStorage(config.patternsDir),
            new SdlAudioOutput, new AlsaMidiInput, new FileSettingsRepository(config.settingsFile));
    machine.apply(defaultBeat());
    if (!machine.startAudio())
        logWarn("No audio output (is SDL2 installed and a sound device present?)");
    if (!machine.startMidi())
        logWarn("MIDI input unavailable (ALSA sequencer or libasound missing?)");
    return machine;
}

/// Modus "server": Bedienung im Browser, Ende mit Strg+C.
private int runServer(ControlDrumMachine machine, ITranslator translator, const AppConfig config,
        string query, Language language)
{
    new WebServer(machine, translator, config, false).run((url) {
        writeln(translator.text(language, "cli.running", url ~ query));
        stdout.flush();
    });
    return 0;
}

version (Desktop)
{
    private enum desktopAvailable = true;

    /// Modus "desktop": Server im Hintergrund, Fenster im Haupt-Thread (GTK verlangt das).
    /// Mit dem Fenster endet auch der Server.
    private int runDesktop(ControlDrumMachine machine, ITranslator translator, AppConfig config,
            string query)
    {
        import core.sync.semaphore : Semaphore;
        import core.thread : Thread;
        import uim.drummachine.presentation.webview.desktop_window : showWindow;
        import vibe.core.core : disableDefaultSignalHandlers;

        // vibe.d würde Strg+C nur in einer Event-Loop des Haupt-Threads auswerten.
        disableDefaultSignalHandlers();

        // Nur das eigene Fenster greift zu: lokal, ohne TLS, auf einem freien Port.
        config.bindAddress = "127.0.0.1";
        config.port = 0;
        config.allowedHosts = config.tlsCertificate = config.tlsKey = null;

        WebServer server;
        string address;
        Exception failure;
        auto started = new Semaphore;
        auto thread = new Thread({
            try
            {
                server = new WebServer(machine, translator, config, true);
                server.run((url) { address = url; started.notify(); });
            }
            catch (Exception e)
            {
                failure = e;
                started.notify();
            }
        }).start();
        started.wait();
        if (failure !is null)
            throw failure;
        scope (exit)
        {
            server.stop();
            thread.join();
        }

        const settings = machine.settings();
        showWindow(AppInfo.name, address ~ query, settings.windowWidth, settings.windowHeight);
        return 0;
    }
}
else
{
    private enum desktopAvailable = false;

    private int runDesktop(ControlDrumMachine, ITranslator, AppConfig, string)
    {
        assert(0); // run() fängt das vorher ab
    }
}
