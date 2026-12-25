/// Eingehender Port: übersetzte Texte.
module uim.drummachine.ports.services.translator;

import uim.drummachine.domain.enumerations.language : Language;

interface ITranslator
{
    /// Text in der Sprache; `{0}`, `{1}` ... werden durch `args` ersetzt.
    /// Fehlt er, gilt Englisch, danach der Schlüssel selbst.
    string text(Language language, string key, string[] args...) const @safe;

    /// Beste unterstützte Sprache zu einem Accept-Language-Header.
    Language negotiate(string acceptLanguage, Language fallback) const @safe;
}
