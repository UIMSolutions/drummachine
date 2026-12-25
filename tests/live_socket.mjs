// Prüft den WebSocket: Eingaben ändern den Zustand, alle Verbindungen sehen ihn, der Takt läuft,
// Unsinn wird verworfen. Aufruf: node live_socket.mjs <port>
const port = process.argv[2];
const open = async () => {
    const socket = new WebSocket(`ws://127.0.0.1:${port}/ws`);
    const client = { state: null, steps: [], send: (t, v) => socket.send(JSON.stringify({ t, ...v })), socket };
    socket.onmessage = e => {
        const m = JSON.parse(e.data);
        if (m.t === "step") client.steps.push(m.step); else client.state = m;
    };
    await new Promise((ok, no) => { socket.onopen = ok; socket.onerror = no; });
    return client;
};
const until = async (name, condition) => {
    for (let i = 0; i < 150; i++) {
        if (condition()) return;
        await new Promise(r => setTimeout(r, 20));
    }
    throw new Error("Zeit abgelaufen: " + name);
};
const [a, b] = [await open(), await open()];
await until("Anfangszustand", () => a.state && b.state);
a.send("volume", { track: 0, value: 33 });
a.send("step", { track: 7, step: 15, on: true });
a.send("mute", { track: 2, on: true });
await until("Änderungen bei b", () => b.state.tracks[0].volume === 33
    && b.state.tracks[7].steps[15] === "x" && b.state.tracks[2].muted);
a.socket.send("kein json");
a.send("step", { track: 99, step: 0, on: true });
a.send("step", { track: "x" });
a.send("instrument", { track: 0, value: -1 });
a.send("gibtsnicht");
a.send("bpm", { value: 200 });
await until("überlebt Unsinn", () => b.state.bpm === 200);
const hits = b.state.tracks[4].hits;
a.send("trigger", { track: 4 });
await until("Anschlag", () => b.state.tracks[4].hits === hits + 1);
a.send("play");
await until("eine Runde", () => b.steps.filter(s => s === 0).length >= 2);
const round = b.steps.slice(b.steps.indexOf(0), b.steps.indexOf(0) + 17);
if (round.join() !== [...Array(16).keys(), 0].join()) throw new Error("Steps ausgelassen: " + round);
a.send("stop");
await until("Stopp", () => b.steps.at(-1) === -1 && !b.state.playing);
a.socket.close(); b.socket.close();
