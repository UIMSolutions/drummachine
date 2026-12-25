/// Fachliche Fehler. Sie tragen einen Code, damit die Präsentation sie in die gewählte
/// Sprache übersetzen kann; `msg` ist die englische Standardmeldung.
module uim.drummachine.domain.exceptions.drum_machine_exception;

enum ErrorCode
{
    invalidName,
    patternNotFound,
    unknownInstrument,
    invalidParameter,
}

class DrumMachineException : Exception
{
    immutable ErrorCode code;
    immutable string detail; /// z. B. der betroffene Pattern-Name

    this(ErrorCode code, string detail = "", string file = __FILE__, size_t line = __LINE__) pure @safe
    {
        this.code = code;
        this.detail = detail;
        super(englishMessage(code, detail), file, line);
    }
}

private string englishMessage(ErrorCode code, string detail) pure @safe
{
    final switch (code)
    {
    case ErrorCode.invalidName:
        return "Invalid name (allowed: letters, digits, - and _)";
    case ErrorCode.patternNotFound:
        return "Pattern not found: " ~ detail;
    case ErrorCode.unknownInstrument:
        return "Unknown instrument: " ~ detail;
    case ErrorCode.invalidParameter:
        return "Invalid value: " ~ detail;
    }
}
