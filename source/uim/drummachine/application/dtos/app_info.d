/// Angaben zu Autor, Version und Lizenz; einzige Quelle für Oberfläche und Kommandozeile.
module uim.drummachine.application.dtos.app_info;

struct AppInfo
{
    enum name       = "D Drum Machine";
    enum command    = "drummachine";
    enum appVersion = "2.0.0";
    enum author     = "Ozan Nurettin Süel";
    enum copyright  = "© 2026 Ozan Nurettin Süel";
    enum license    = "MIT";
    enum thirdParty = "vibe.d (MIT) · uim-foundation, uim-framework, uim-domains (Apache-2.0) · "
        ~ "Tabler 1.0.0 (MIT) · htmx 2.0.11 (0BSD) · SDL 2 (zlib) · webview (MIT)";
}
