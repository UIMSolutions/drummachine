/// Typsichere Konfiguration. Vorrang: eingebettete Vorgaben < config/default.yaml
/// < Umgebungsvariablen (< Kommandozeile, siehe presentation.cli).
module uim.drummachine.infrastructure.configuration.app_config;

import std.conv : ConvException, to;
import std.exception : enforce;
import std.file : exists, readText;
import std.string : toUpper;
import std.traits : FieldNameTuple;
import uim.foundation.json : JSONType;
import uim.foundation.yaml : loadConfiguration;

enum RunMode
{
    auto_,
    desktop,
    server,
}

enum StorageKind
{
    filesystem,
    memory,
}

struct AppConfig
{
    RunMode mode;
    string bindAddress;
    ushort port;
    string allowedHosts;
    string tlsCertificate;
    string tlsKey;
    string language;
    string logLevel;
    StorageKind storage;
    string patternsDir;
    string settingsFile;
    string translationsDir;

    bool tls() const pure nothrow @nogc @safe { return tlsCertificate.length > 0; }
}

AppConfig loadConfig(string path, const string[string] environment)
{
    string[] documents = [import("default.yaml")];
    if (path.exists)
        documents ~= path.readText;
    return parseConfig(documents, environment);
}

/// Spätere Dokumente überschreiben frühere.
AppConfig parseConfig(string[] documents, const string[string] environment)
{
    auto values = loadConfiguration(documents).object;
    AppConfig config;
    foreach (name; FieldNameTuple!AppConfig)
    {
        string text;
        if (auto variable = environmentName(name) in environment)
            text = *variable;
        else if (auto value = name in values)
            text = value.type == JSONType.string ? value.str : value.toString();
        else
            throw new Exception("Missing configuration value: " ~ name);
        __traits(getMember, config, name) =
            parseValue!(typeof(__traits(getMember, config, name)))(name, text);
    }
    enforce((config.tlsCertificate.length > 0) == (config.tlsKey.length > 0),
        "tlsCertificate and tlsKey must be set together");
    return config;
}

/// Wandelt einen Text in den Typ des Feldes; auch für die Kommandozeile.
T parseValue(T)(string name, string text)
{
    try
    {
        static if (is(T == RunMode))
            return text == "auto" ? RunMode.auto_ : text.to!RunMode;
        else
            return text.to!T;
    }
    catch (ConvException)
        throw new Exception("Invalid value for " ~ name ~ ": " ~ text);
}

/// patternsDir -> DRUMMACHINE_PATTERNS_DIR
private string environmentName(string name)
{
    string result = "DRUMMACHINE_";
    foreach (c; name)
    {
        if (c >= 'A' && c <= 'Z')
            result ~= '_';
        result ~= c;
    }
    return result.toUpper;
}
