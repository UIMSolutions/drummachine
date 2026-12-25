module uim.drummachine.infrastructure.tests.app_config_test;

version (unittest):

import std.exception : assertThrown;
import uim.drummachine.infrastructure.configuration.app_config;
import uim.drummachine.presentation.cli.options;

private enum defaults = import("default.yaml");

unittest // Vorrang: Vorgaben < Datei < Umgebung < Kommandozeile
{
    auto c = parseConfig([defaults], null);
    assert(c.mode == RunMode.auto_ && c.port == 8770 && c.bindAddress == "127.0.0.1" && !c.tls);
    c = parseConfig([defaults, "port: 1000\nlanguage: \"fr\""], ["DRUMMACHINE_PORT": "2000"]);
    assert(c.port == 2000 && c.language == "fr");
    c = parseConfig([defaults], ["DRUMMACHINE_PATTERNS_DIR": "/tmp/p", "DRUMMACHINE_STORAGE": "memory"]);
    assert(c.patternsDir == "/tmp/p" && c.storage == StorageKind.memory);

    auto o = parseCommandLine(["x", "--mode=server", "--port=3000", "--lang=ja"], c);
    assert(c.mode == RunMode.server && c.port == 3000 && c.language == "ja" && o.languageGiven);
}

unittest // Fehler werden gemeldet statt übergangen
{
    assertThrown(parseConfig([defaults], ["DRUMMACHINE_PORT": "abc"]));
    assertThrown(parseConfig([defaults], ["DRUMMACHINE_MODE": "tv"]));
    assertThrown(parseConfig([defaults], ["DRUMMACHINE_TLS_KEY": "key.pem"]));
    auto c = parseConfig([defaults], null);
    assertThrown(parseCommandLine(["x", "--lang=xx"], c));
    assertThrown(parseCommandLine(["x", "extra"], c));
    assertThrown(parseCommandLine(["x", "--unknown"], c));
}
