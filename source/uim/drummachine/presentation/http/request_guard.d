/// Weist Anfragen fremder Webseiten ab (DNS-Rebinding, Cross-Site-Requests) und setzt
/// Sicherheits-Header.
module uim.drummachine.presentation.http.request_guard;

import std.algorithm : canFind, map;
import std.array : array, split;
import std.string : indexOf, lastIndexOf, strip, toLower;
import vibe.http.common : HTTPStatus;
import vibe.http.server : HTTPServerRequest, HTTPServerResponse;

@safe:

struct RequestGuard
{
    private string[] hosts;

    /// `allowedHosts`: weitere Rechnernamen, durch Komma getrennt.
    this(string bindAddress, string allowedHosts)
    {
        hosts = ["127.0.0.1", "localhost", "[::1]", bindAddress.toLower]
            ~ allowedHosts.split(",").map!(h => h.strip.toLower).array;
    }

    void check(HTTPServerRequest req, HTTPServerResponse res)
    {
        immutable host = req.headers.get("Host", "");
        if (!accepts(host, req.headers.get("Origin", "")))
        {
            res.statusCode = HTTPStatus.forbidden;
            res.writeBody("forbidden", "text/plain");
            return;
        }
        // Ältere WebKit-Versionen zählen ws:// nicht zu 'self'.
        res.headers["Content-Security-Policy"] =
            "default-src 'none'; script-src 'self'; style-src 'self'; img-src 'self' data:; "
            ~ "font-src 'self'; connect-src 'self' ws://" ~ host ~ " wss://" ~ host
            ~ "; form-action 'self'; base-uri 'none'; frame-ancestors 'none'";
        res.headers["X-Content-Type-Options"] = "nosniff";
        res.headers["Referrer-Policy"] = "no-referrer";
    }

    bool accepts(string host, string origin) const pure
    {
        immutable name = hostName(host.toLower);
        if (!name.length || !hosts.canFind(name))
            return false;
        if (!origin.length)
            return true;
        immutable scheme = origin.indexOf("://");
        return scheme > 0 && origin[scheme + 3 .. $].toLower == host.toLower;
    }
}

/// "localhost:8770" -> "localhost", "[::1]:8770" -> "[::1]"
private string hostName(string host) pure
{
    immutable colon = host.lastIndexOf(':');
    return colon > host.lastIndexOf(']') ? host[0 .. colon] : host;
}

unittest
{
    const guard = RequestGuard("0.0.0.0", "studio.local, 192.168.1.20");
    assert(guard.accepts("localhost:8770", ""));
    assert(guard.accepts("[::1]:8770", ""));
    assert(guard.accepts("Studio.local", "https://studio.local"));
    assert(guard.accepts("192.168.1.20:8770", "http://192.168.1.20:8770"));
    assert(!guard.accepts("evil.example", ""));
    assert(!guard.accepts("", ""));
    assert(!guard.accepts("localhost:8770", "http://evil.example"));
    assert(!guard.accepts("localhost:8770", "http://localhost:9999"));
    assert(!guard.accepts("localhost:8770", "null"));
}
