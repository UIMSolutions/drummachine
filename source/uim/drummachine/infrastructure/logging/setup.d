module uim.drummachine.infrastructure.logging.setup;

import std.conv : ConvException, to;
import vibe.core.log : LogLevel, setLogLevel;

/// Erlaubt sind die Namen aus vibe.core.log.LogLevel, etwa info oder debug_.
void configureLogging(string level)
{
    try
        setLogLevel(level.to!LogLevel);
    catch (ConvException)
        throw new Exception("Invalid value for logLevel: " ~ level);
}
