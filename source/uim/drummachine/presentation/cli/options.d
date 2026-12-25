/// Kommandozeile: Optionen, Hilfe und Versionsausgabe.
module uim.drummachine.presentation.cli.options;

import std.algorithm : map;
import std.array : join;
import std.exception : enforce;
import std.format : format;
import std.getopt : getopt;
import std.process : environment;
import std.traits : EnumMembers;
import uim.drummachine.application.dtos.app_info : AppInfo;
import uim.drummachine.domain.enumerations.language;
import uim.drummachine.infrastructure.configuration.app_config;
import uim.drummachine.ports.services.translator : ITranslator;

struct CliOptions
{
    bool help, showVersion;
    bool languageGiven; /// --lang geht vor einer gespeicherten Auswahl
}

/// Überträgt die Kommandozeile auf die Konfiguration; wirft bei unbekannten Optionen.
CliOptions parseCommandLine(string[] args, ref AppConfig config)
{
    CliOptions o;
    string mode, language;
    getopt(args, "mode|m", &mode, "port|p", &config.port, "bind|b", &config.bindAddress,
        "lang|l", &language, "help|h", &o.help, "version|v", &o.showVersion);
    enforce(args.length <= 1, "Unexpected argument: " ~ (args.length > 1 ? args[1] : ""));
    if (mode.length)
        config.mode = parseValue!RunMode("mode", mode);
    if (language.length)
    {
        config.language = language;
        o.languageGiven = true;
    }
    Language parsed;
    enforce(config.language == "auto" || tryParseLanguage(config.language, parsed),
        "Unsupported language: " ~ config.language ~ " (" ~ languageCodes ~ ")");
    return o;
}

/// Sprache für Konsolenausgaben: Konfiguration, sonst Systemsprache, sonst Englisch.
Language consoleLanguage(string configured)
{
    Language l;
    if (tryParseLanguage(configured, l))
        return l;
    foreach (name; ["LC_ALL", "LC_MESSAGES", "LANG"])
    {
        immutable v = environment.get(name, "");
        if (v.length)
            return tryParseLanguage(v, l) ? l : Language.english;
    }
    return Language.english;
}

string helpText(const ITranslator t, Language l)
{
    return format("%s %s\n%s\n\n%s: %s [--mode=desktop|server] [--port=8770] [--lang=%s]\n\n"
        ~ "  -m, --mode     %s\n  -p, --port     %s\n  -b, --bind     %s\n  -l, --lang     %s\n"
        ~ "  -h, --help     %s\n  -v, --version  %s",
        AppInfo.name, AppInfo.appVersion, t.text(l, "about.description"),
        t.text(l, "cli.usage"), AppInfo.command, languageCodes,
        t.text(l, "cli.mode"), t.text(l, "cli.port"), t.text(l, "cli.bind"),
        t.text(l, "cli.lang"), t.text(l, "cli.help"), t.text(l, "cli.version"));
}

string versionText(const ITranslator t, Language l)
{
    return format("%s %s\n%s: %s\n%s: %s\n%s: %s",
        AppInfo.name, AppInfo.appVersion,
        t.text(l, "about.author"), AppInfo.author,
        t.text(l, "about.copyright"), AppInfo.copyright,
        t.text(l, "about.license"), AppInfo.license);
}

private string languageCodes()
{
    return [EnumMembers!Language].map!(l => cast(string) l).join("|");
}
