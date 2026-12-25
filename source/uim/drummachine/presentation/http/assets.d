/// Statische Dateien, in die Binärdatei eingebettet: kein CDN, läuft ohne Internet.
module uim.drummachine.presentation.http.assets;

import std.digest : toHexString;
import std.digest.crc : crc32Of;
import vibe.http.router : URLRouter;
import vibe.http.server : HTTPServerRequest, HTTPServerRequestDelegate, HTTPServerResponse;

private struct Asset
{
    string name, contentType, content;
}

private immutable Asset[] assets = [
    Asset("tabler.min.css", "text/css; charset=utf-8", import("assets/tabler.min.css")),
    Asset("app.css", "text/css; charset=utf-8", import("assets/app.css")),
    Asset("htmx.min.js", "text/javascript; charset=utf-8", import("assets/htmx.min.js")),
    Asset("app.js", "text/javascript; charset=utf-8", import("assets/app.js")),
];

/// Prüfsumme über alle Dateien; steht in den Adressen, damit Browser sie lange behalten dürfen.
string assetVersion()
{
    string all;
    foreach (a; assets)
        all ~= a.content;
    return crc32Of(all).toHexString.idup;
}

void registerAssets(URLRouter router)
{
    foreach (a; assets)
        router.get("/assets/" ~ a.name, serve(a));
}

private HTTPServerRequestDelegate serve(immutable Asset asset)
{
    return (HTTPServerRequest req, HTTPServerResponse res) @safe {
        res.headers["Cache-Control"] = "public, max-age=31536000, immutable";
        res.writeBody(asset.content, asset.contentType);
    };
}
