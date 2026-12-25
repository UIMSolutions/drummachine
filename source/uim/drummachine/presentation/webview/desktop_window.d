/// Natives Fenster auf Basis von webview-d (unter Linux WebKitGTK).
module uim.drummachine.presentation.webview.desktop_window;

version (Desktop):

import std.exception : enforce;
import std.string : toStringz;
import webview.raw;

/// Öffnet das Fenster und kehrt zurück, wenn es geschlossen ist.
/// Muss im Haupt-Thread laufen.
void showWindow(string title, string url, int width, int height)
{
    auto window = webview_create(0, null);
    enforce(window !is null, "The window cannot be opened (no graphical session?)");
    scope (exit)
        webview_destroy(window);
    webview_set_title(window, title.toStringz);
    webview_set_size(window, width, height, WEBVIEW_HINT_NONE);
    webview_navigate(window, url.toStringz);
    webview_run(window);
}
