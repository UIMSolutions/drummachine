/// WebSocket `/ws`: nimmt Eingaben ohne Verzögerung an und meldet den laufenden Zustand
/// (auch Änderungen durch MIDI, Aufnahme oder andere Fenster).
module uim.drummachine.presentation.web.live_socket;

import core.time : msecs;
import vibe.core.log : logDebug, logWarn;
import vibe.data.json : Json, parseJsonString, serializeToJson;
import vibe.http.websockets : WebSocket;
import uim.drummachine.domain.exceptions.drum_machine_exception;
import uim.drummachine.ports.usecases.drum_machine : IDrumMachine;

final class LiveSocket
{
    /// Abstand, in dem der Zustand geprüft wird; bei 200 BPM dauert ein Step 75 ms.
    private enum pollInterval = 20.msecs;

    private IDrumMachine machine;
    private bool desktop;

    this(IDrumMachine machine, bool desktop)
    {
        this.machine = machine;
        this.desktop = desktop;
    }

    void run(scope WebSocket socket) @trusted nothrow
    {
        try
        {
            string sentState;
            int sentStep = int.min;
            while (socket.connected)
            {
                auto state = machine.state();
                if (state.step != sentStep)
                {
                    sentStep = state.step;
                    socket.send(Json(["t": Json("step"), "step": Json(sentStep)]).toString());
                }
                state.step = -1; // läuft getrennt, sonst ginge bei jedem Step alles übers Netz
                auto json = serializeToJson(state);
                json["t"] = "state";
                immutable text = json.toString();
                if (text != sentState)
                {
                    sentState = text;
                    socket.send(text);
                }

                if (!socket.waitForData(pollInterval))
                    continue;
                do
                    receive(socket.receiveText());
                while (socket.connected && socket.dataAvailableForRead);
            }
        }
        catch (Exception e)
            logDebug("WebSocket closed: %s", e.msg);
    }

    private void receive(string message)
    {
        try
            dispatch(parseJsonString(message));
        catch (Exception e)
            logWarn("Ignored message: %s", e.msg);
    }

    private void dispatch(Json m)
    {
        int number(string key) { return m[key].get!int; }
        bool flag(string key) { return m[key].get!bool; }

        switch (m["t"].get!string)
        {
        case "play": return machine.play();
        case "stop": return machine.stop();
        case "record": return machine.setRecording(flag("on"));
        case "bpm": return machine.setBpm(number("value"));
        case "step": return machine.setStep(number("track"), number("step"), flag("on"));
        case "instrument":
            machine.setInstrument(number("track"), number("value"));
            return machine.trigger(number("track")); // Vorhören
        case "volume": return machine.setVolume(number("track"), number("value"));
        case "mute": return machine.setMuted(number("track"), flag("on"));
        case "trigger": return machine.trigger(number("track"));
        case "baseNote":
            machine.setMidiBaseNote(number("value"));
            return machine.saveSettings();
        case "window":
            if (desktop)
                machine.setWindowSize(number("width"), number("height"));
            return;
        default:
            throw new DrumMachineException(ErrorCode.invalidParameter, "message type");
        }
    }
}
