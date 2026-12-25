module uim.drummachine.persistence.tests.persistence_test;

version (unittest):

static import std.file;
import std.path : buildPath;
import std.regex : ctRegex, matchAll;
import std.algorithm : map, sort;
import std.array : array;
import std.conv : to;
import std.process : thisProcessID;
import std.traits : EnumMembers;
import uim.drummachine.application.dtos.settings;
import uim.drummachine.application.services.translation_service;
import uim.drummachine.domain.entities.stored_pattern;
import uim.drummachine.domain.enumerations.language;
import uim.drummachine.domain.exceptions.drum_machine_exception : ErrorCode;
import uim.drummachine.domain.types.pattern_data;
import uim.drummachine.persistence.mappers.settings_mapper;
import uim.drummachine.persistence.repositories.embedded_translation_repository;
import uim.drummachine.persistence.repositories.file_pattern_repository;
import uim.drummachine.persistence.repositories.file_settings_repository;
import uim.drummachine.persistence.repositories.file_translation_repository;

private string temporaryDirectory(string name)
{
    return buildPath(std.file.tempDir, "drummachine-" ~ name ~ "-" ~ thisProcessID.to!string);
}

unittest // Einstellungen: Rundreise und Standardwerte bei Unsinn
{
    Settings s;
    s.language = "tr";
    s.midiBaseNote = 48;
    s.volumes[7] = 5;
    s.muted[1] = true;
    s.windowWidth = 1400;
    s.lastPattern = "groove_2";
    assert(parseSettings(formatSettings(s)) == s);

    auto broken = parseSettings(
        "language=klingon\nmidiBaseNote=abc\nvolumes=1,500\nfoo=bar\nwindowWidth=5");
    Settings expected;
    expected.volumes[0] = 1;
    assert(broken == expected);
}

unittest // Einstellungen und Patterns als Dateien
{
    immutable dir = temporaryDirectory("files");
    scope (exit)
        if (std.file.exists(dir))
            std.file.rmdirRecurse(dir);

    auto settings = new FileSettingsRepository(buildPath(dir, "sub", "settings.conf"));
    assert(settings.load() == Settings.init); // noch keine Datei
    Settings s;
    s.language = "fr";
    settings.save(s);
    assert(settings.load() == s);

    auto patterns = new FilePatternRepository(buildPath(dir, "patterns"));
    assert(patterns.names() == [] && !patterns.exists("b"));
    patterns.save(StoredPattern("b", defaultBeat()));
    patterns.save(StoredPattern("a"));
    assert(patterns.names() == ["a", "b"]);
    assert(patterns.getById("b").data == defaultBeat());
    patterns.remove(StoredPattern("a"));
    assert(patterns.names() == ["b"]);
}

unittest // Jede Sprache hat dieselben Schlüssel und Platzhalter wie Englisch
{
    auto source = new EmbeddedTranslationRepository;
    auto reference = source.load(Language.english);
    static auto placeholders(string text)
    {
        return text.matchAll(ctRegex!`\{\d\}`).map!(m => m.hit.to!string).array.sort.array;
    }

    foreach (language; EnumMembers!Language)
    {
        auto texts = source.load(language);
        assert(texts.length == reference.length, language);
        foreach (key, text; reference)
        {
            assert(key in texts && texts[key].length, language ~ ": " ~ key);
            assert(placeholders(texts[key]) == placeholders(text), language ~ ": " ~ key);
        }
        foreach (code; EnumMembers!ErrorCode)
            assert("error." ~ code.to!string in texts);
    }
}

unittest // Dateien überschreiben eingebettete Texte; Platzhalter; Sprachwahl
{
    immutable dir = temporaryDirectory("i18n");
    std.file.mkdirRecurse(dir);
    scope (exit)
        std.file.rmdirRecurse(dir);
    std.file.write(buildPath(dir, "de.json"), `{"help.title": "Anleitung"}`);

    auto t = new TranslationService(new EmbeddedTranslationRepository,
            new FileTranslationRepository(dir));
    assert(t.text(Language.german, "help.title") == "Anleitung");
    assert(t.text(Language.german, "app.close") == "Schließen");
    assert(t.text(Language.spanish, "status.saved", "x") == "Guardado: x");
    assert(t.text(Language.spanish, "no.such.key") == "no.such.key");

    assert(t.negotiate("it, fr;q=0.8, ja;q=0.9", Language.english) == Language.japanese);
    assert(t.negotiate("de-AT", Language.english) == Language.german);
    assert(t.negotiate("it, tr;q=0", Language.english) == Language.english);
    assert(t.negotiate("", Language.english) == Language.english);
}
