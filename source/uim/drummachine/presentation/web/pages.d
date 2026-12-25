/// Serverseitig gerenderte Seiten (Diet, tabler.io) und htmx-Fragmente.
module uim.drummachine.presentation.web.pages;

import core.time : days;
import std.conv : to;
import std.typecons : Nullable;
import vibe.core.log : logError;
import vibe.http.common : Cookie, HTTPStatus;
import vibe.http.router : URLRouter;
import vibe.http.server : HTTPServerRequest, HTTPServerRequestDelegate, HTTPServerResponse, render;
import uim.drummachine.application.dtos.settings : Settings;
import uim.drummachine.domain.entities.stored_pattern : sanitizeName;
import uim.drummachine.domain.enumerations.language;
import uim.drummachine.domain.exceptions.drum_machine_exception;
import uim.drummachine.ports.gateways.midi_input : MidiSource;
import uim.drummachine.ports.services.translator : ITranslator;
import uim.drummachine.ports.usecases.drum_machine : IDrumMachine;
import uim.drummachine.presentation.web.page_view : PageView;

final class Pages
{
    private enum cookieName = "drummachine_lang";
    private IDrumMachine machine;
    private ITranslator translator;
    private string configuredLanguage;
    private bool desktop, secure;
    private string assetVersion;

    this(IDrumMachine machine, ITranslator translator, string configuredLanguage, bool desktop,
            bool secure, string assetVersion)
    {
        this.machine = machine;
        this.translator = translator;
        this.configuredLanguage = configuredLanguage;
        this.desktop = desktop;
        this.secure = secure;
        this.assetVersion = assetVersion;
    }

    void register(URLRouter router)
    {
        router.get("/", handle(&index));
        router.get("/help", handle(&help));
        router.get("/about", handle(&about));

        router.post("/patterns", handle(&save));
        router.post("/patterns/load", handle(&load));
        router.post("/patterns/delete", handle(&remove));
        router.post("/clear", handle(&clear));
        router.get("/text", handle(&gridToText));
        router.post("/text", handle(&textToGrid));

        router.get("/midi", handle(&midi));
        router.post("/midi/connect", handle(&connect));
        router.post("/midi/disconnect", handle(&disconnect));

        // Im Browser lädt man die WAV-Datei herunter, das Fenster schreibt sie auf die Platte.
        if (desktop)
            router.post("/export", handle(&exportFile));
        else
            router.get("/export", handle(&download));
    }

    private alias Handler = void delegate(ref Exchange);

    /// Eine Anfrage mit allem, was zum Antworten nötig ist.
    private struct Exchange
    {
        HTTPServerRequest req;
        HTTPServerResponse res;
        PageView view;

        string form(string key) { return req.form.get(key, ""); }
        /// htmx holt nur ein Fragment, ein direkter Aufruf die ganze Seite.
        bool isFragment() { return req.headers.get("HX-Request", "") == "true"; }
        void show(string template_)(string message = null, bool failed = false)
        {
            res.render!(template_, view, message, failed);
        }
    }

    /// Gemeinsamer Rahmen: Sprache bestimmen, Fehler übersetzt melden.
    private HTTPServerRequestDelegate handle(Handler handler)
    {
        return (HTTPServerRequest req, HTTPServerResponse res) @trusted {
            res.headers["Cache-Control"] = "no-store";
            auto x = Exchange(req, res, view(req, res));
            try
                handler(x);
            catch (DrumMachineException e)
                fail(x, HTTPStatus.badRequest, x.view.t("error." ~ e.code.to!string, e.detail));
            catch (Exception e)
            {
                logError("%s %s: %s", req.method, req.requestPath, e.msg);
                if (res.headerWritten)
                    throw e;
                fail(x, HTTPStatus.internalServerError, x.view.t("error.internal", e.msg));
            }
        };
    }

    /// Nur die Statuszeile ändern, das Ziel der Anfrage bleibt stehen.
    private static void fail(ref Exchange x, HTTPStatus status, string message)
    {
        x.res.statusCode = status;
        x.res.headers["HX-Reswap"] = "none";
        x.show!"_status.dt"(message, true);
    }

    // ---- Seiten ----

    private void index(ref Exchange x)
    {
        x.view.patterns = machine.listPatterns();
        x.view.patternText = machine.patternText();
        x.view.midiSources = machine.midiSources();
        x.show!"index.dt";
    }

    private void help(ref Exchange x)
    {
        if (x.isFragment) x.show!"_help.dt";
        else x.show!"help.dt";
    }

    private void about(ref Exchange x)
    {
        if (x.isFragment) x.show!"_about.dt";
        else x.show!"about.dt";
    }

    // ---- Patterns ----

    private void save(ref Exchange x)
    {
        showPatterns(x, "status.saved", machine.savePattern(x.form("name")));
    }

    private void load(ref Exchange x)
    {
        showPatterns(x, "status.loaded", machine.loadPattern(x.form("name")));
    }

    private void remove(ref Exchange x)
    {
        immutable name = machine.deletePattern(x.form("name"));
        x.view.patterns = machine.listPatterns();
        x.show!"_patterns.dt"(x.view.t("status.deleted", name));
    }

    private void showPatterns(ref Exchange x, string messageKey, string name)
    {
        x.view.patternName = name;
        x.view.patterns = machine.listPatterns();
        x.view.patternText = machine.patternText();
        x.show!"_patterns_changed.dt"(x.view.t(messageKey, name));
    }

    private void clear(ref Exchange x)
    {
        machine.clear();
        x.show!"_status.dt"(x.view.t("status.cleared"));
    }

    private void gridToText(ref Exchange x)
    {
        x.view.patternText = machine.patternText();
        x.show!"_text.dt"(x.view.t("status.textFromGrid"));
    }

    private void textToGrid(ref Exchange x)
    {
        machine.applyText(x.form("text"));
        x.show!"_status.dt"(x.view.t("status.gridFromText"));
    }

    private void exportFile(ref Exchange x)
    {
        x.show!"_status.dt"(x.view.t("status.wavWritten", machine.exportWav(x.form("name"))));
    }

    private void download(ref Exchange x)
    {
        immutable name = sanitizeName(x.req.query.get("name", ""));
        x.res.headers["Content-Disposition"] =
            `attachment; filename="` ~ (name.length ? name : "pattern") ~ `.wav"`;
        x.res.writeBody(machine.renderWav(), "audio/wav");
    }

    // ---- MIDI ----

    private void midi(ref Exchange x) { showMidi(x, null); }

    private void connect(ref Exchange x)
    {
        auto source = findSource(x.form("source"));
        if (source.isNull)
            return showMidi(x, null);
        immutable ok = machine.connectMidi(source.get.client, source.get.port);
        showMidi(x, x.view.t(ok ? "midi.connected" : "midi.failed", source.get.name), !ok);
    }

    private void disconnect(ref Exchange x)
    {
        auto source = findSource(x.form("source"));
        if (source.isNull)
            return showMidi(x, null);
        machine.disconnectMidi(source.get.client, source.get.port);
        showMidi(x, x.view.t("midi.disconnected", source.get.name));
    }

    private void showMidi(ref Exchange x, string message, bool failed = false)
    {
        x.view.midiSources = machine.midiSources();
        x.show!"_midi.dt"(message, failed);
    }

    /// Sucht "client:port" unter den vorhandenen Quellen; leer, wenn das Gerät weg ist.
    private Nullable!MidiSource findSource(string id)
    {
        foreach (s; machine.midiSources())
            if (s.client.to!string ~ ":" ~ s.port.to!string == id)
                return Nullable!MidiSource(s);
        return Nullable!MidiSource.init;
    }

    // ---- Sprache ----

    private PageView view(HTTPServerRequest req, HTTPServerResponse res)
    {
        const settings = machine.settings();
        PageView v = {
            language: language(req, res, settings), desktop: desktop, assetVersion: assetVersion,
            state: machine.state(), patternName: settings.lastPattern, translator: translator
        };
        return v;
    }

    /// Vorrang: ?lang= (wird gemerkt), gemerkte Auswahl, Konfiguration, Accept-Language, Englisch.
    /// Das Fenster merkt sie sich in den Einstellungen, der Browser in einem Cookie.
    private Language language(HTTPServerRequest req, HTTPServerResponse res, in Settings settings)
    {
        Language l;
        if (tryParseLanguage(req.query.get("lang", ""), l))
        {
            if (desktop)
                machine.setLanguage(l);
            else
                rememberInCookie(res, l);
            return l;
        }
        if (tryParseLanguage(desktop ? settings.language : req.cookies.get(cookieName, ""), l)
                || tryParseLanguage(configuredLanguage, l))
            return l;
        return translator.negotiate(req.headers.get("Accept-Language", ""), Language.english);
    }

    private void rememberInCookie(HTTPServerResponse res, Language l)
    {
        auto cookie = new Cookie;
        cookie.value = l;
        cookie.path = "/";
        cookie.maxAge = 365.days;
        cookie.httpOnly = true;
        cookie.secure = secure;
        cookie.sameSite = Cookie.SameSite.strict;
        res.cookies[cookieName] = cookie;
    }
}
