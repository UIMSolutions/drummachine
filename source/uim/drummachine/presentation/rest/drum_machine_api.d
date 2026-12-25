/// REST-Schnittstelle unter /api/v1 (JSON), z. B. für Skripte und Fernsteuerung.
module uim.drummachine.presentation.rest.drum_machine_api;

import vibe.http.common : HTTPMethod, HTTPStatus, HTTPStatusException;
import vibe.web.rest : method, path;
import uim.drummachine.application.dtos.machine_state : MachineState;
import uim.drummachine.domain.exceptions.drum_machine_exception;
import uim.drummachine.domain.types.instruments : instrumentNames;
import uim.drummachine.ports.usecases.drum_machine : IDrumMachine;

struct PatternName
{
    string name;
}

@path("/api/v1/")
interface IDrumMachineApi
{
@safe:
    @method(HTTPMethod.GET) @path("state")
    MachineState state();

    @method(HTTPMethod.GET) @path("instruments")
    string[] instruments();

    @method(HTTPMethod.POST) @path("play")
    void play();

    @method(HTTPMethod.POST) @path("stop")
    void stop();

    @method(HTTPMethod.PUT) @path("bpm")
    void setTempo(int bpm);

    /// Aktuelles Raster im Textformat.
    @method(HTTPMethod.GET) @path("grid")
    string grid();

    @method(HTTPMethod.PUT) @path("grid")
    void replaceGrid(string text);

    @method(HTTPMethod.GET) @path("patterns")
    string[] patterns();

    /// Speichert das aktuelle Raster unter dem Namen.
    @method(HTTPMethod.PUT) @path("patterns/:name")
    PatternName savePattern(string _name);

    @method(HTTPMethod.POST) @path("patterns/:name/load")
    PatternName loadPattern(string _name);

    @method(HTTPMethod.DELETE) @path("patterns/:name")
    void deletePattern(string _name);
}

final class DrumMachineApi : IDrumMachineApi
{
    private IDrumMachine machine;

    this(IDrumMachine machine) { this.machine = machine; }

@trusted:

    MachineState state() { return machine.state(); }
    string[] instruments() { return instrumentNames.dup; }
    void play() { machine.play(); }
    void stop() { machine.stop(); }
    void setTempo(int bpm) { machine.setBpm(bpm); }
    string grid() { return machine.patternText(); }
    void replaceGrid(string text) { machine.applyText(text); }
    string[] patterns() { return machine.listPatterns(); }
    PatternName savePattern(string _name) { return PatternName(checked(machine.savePattern(_name))); }
    PatternName loadPattern(string _name) { return PatternName(checked(machine.loadPattern(_name))); }
    void deletePattern(string _name) { checked(machine.deletePattern(_name)); }
}

/// Übersetzt fachliche Fehler in HTTP-Statuscodes.
private string checked(lazy string action)
{
    try
        return action;
    catch (DrumMachineException e)
        throw new HTTPStatusException(e.code == ErrorCode.patternNotFound
                ? HTTPStatus.notFound : HTTPStatus.badRequest, e.msg);
}
