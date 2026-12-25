/// vibe.d-Webserver; bedient Seiten, WebSocket und REST in beiden Modi.
module uim.drummachine.presentation.http.web_server;

import std.algorithm : canFind;
import std.conv : to;
import vibe.core.core : exitEventLoop, runEventLoop, runTask;
import vibe.core.sync : createSharedManualEvent, ManualEvent;
import vibe.http.router : URLRouter;
import vibe.http.server : HTTPListener, HTTPServerSettings, listenHTTP;
import vibe.http.websockets : handleWebSockets;
import vibe.stream.tls : createTLSContext, TLSContextKind;
import vibe.web.rest : registerRestInterface;
import uim.drummachine.infrastructure.configuration.app_config : AppConfig;
import uim.drummachine.ports.services.translator : ITranslator;
import uim.drummachine.ports.usecases.drum_machine : IDrumMachine;
import uim.drummachine.presentation.http.assets;
import uim.drummachine.presentation.http.request_guard : RequestGuard;
import uim.drummachine.presentation.rest.drum_machine_api : DrumMachineApi;
import uim.drummachine.presentation.web.live_socket : LiveSocket;
import uim.drummachine.presentation.web.pages : Pages;

final class WebServer
{
    private URLRouter router;
    private HTTPServerSettings settings;
    private string scheme;
    private shared ManualEvent stopRequest;

    /// `desktop`: Die Oberfläche läuft im eigenen Fenster statt im Browser.
    this(IDrumMachine machine, ITranslator translator, const AppConfig config, bool desktop)
    {
        stopRequest = createSharedManualEvent();
        scheme = config.tls ? "https://" : "http://";

        auto guard = RequestGuard(config.bindAddress, config.allowedHosts);
        auto socket = new LiveSocket(machine, desktop);
        router = new URLRouter;
        router.any("*", (req, res) @safe { guard.check(req, res); });
        router.get("/ws", handleWebSockets(&socket.run));
        registerAssets(router);
        router.registerRestInterface(new DrumMachineApi(machine));
        new Pages(machine, translator, config.language, desktop, config.tls, assetVersion())
            .register(router);

        settings = new HTTPServerSettings;
        settings.bindAddresses = [config.bindAddress];
        settings.port = config.port;
        settings.serverString = null;
        if (config.tls)
        {
            settings.tlsContext = createTLSContext(TLSContextKind.server);
            settings.tlsContext.useCertificateChainFile(config.tlsCertificate);
            settings.tlsContext.usePrivateKeyFile(config.tlsKey);
        }
    }

    /// Startet den Server und blockiert, bis er per Signal oder stop() endet.
    /// `onStarted` erhält die Adresse, sobald der Port wirklich belegt ist.
    void run(scope void delegate(string url) onStarted)
    {
        HTTPListener listener = listenHTTP(settings, router);
        scope (exit)
            listener.stopListening();
        runTask(() nothrow {
            stopRequest.waitUninterruptible();
            exitEventLoop();
        });
        onStarted(url(listener.bindAddresses[0].port));
        runEventLoop();
    }

    /// Beendet run(); darf aus jedem Thread kommen.
    void stop() { stopRequest.emit(); }

    private string url(ushort port) const
    {
        immutable address = settings.bindAddresses[0];
        immutable host = address == "0.0.0.0" || address == "::" ? "127.0.0.1"
            : address.canFind(':') ? "[" ~ address ~ "]" : address;
        return scheme ~ host ~ ":" ~ port.to!string ~ "/";
    }
}
