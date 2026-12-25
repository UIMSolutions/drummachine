"use strict";
const $ = id => document.getElementById(id);
const desktop = document.body.dataset.desktop === "1";

// ---- Dialog für Hilfe und Info ----
document.addEventListener("htmx:afterSwap", e => {
    if (e.detail.target.id !== "dialog-body") return;
    if (!$("dialog").open) $("dialog").showModal();
    $("dialog").scrollTop = 0;
});
$("dialog").addEventListener("click", e => { if (e.target === $("dialog")) $("dialog").close(); });

// ---- Sprache: Name und Text überstehen das Neuladen ----
const KEPT = ["pattern-name", "pattern-text"];
$("language").addEventListener("change", () => {
    for (const id of KEPT) if ($(id)) sessionStorage.setItem(id, $(id).value);
    $("language-form").submit();
});
for (const id of KEPT) {
    const kept = sessionStorage.getItem(id);
    if ($(id) && kept !== null) {
        $(id).value = kept;
        sessionStorage.removeItem(id);
    }
}

if ($("play")) startMachine();

function startMachine() {
    const rows = [...document.querySelectorAll(".track[data-track]")].map((row, track) => ({
        track,
        led: row.querySelector(".led"),
        instrument: row.querySelector(".instrument"),
        cells: [...row.querySelectorAll(".cell")],
        mute: row.querySelector(".mute"),
        volume: row.querySelector(".volume"),
        hits: null,
        timer: 0,
    }));
    const heads = [...document.querySelectorAll(".head")];
    let socket, state = null, step = -1;

    // ---- Verbindung ----
    function connect() {
        socket = new WebSocket(location.origin.replace(/^http/, "ws") + "/ws");
        socket.onopen = () => showConnection(true);
        socket.onmessage = e => {
            const message = JSON.parse(e.data);
            if (message.t === "step") showStep(message.step);
            else { state = message; showState(); }
        };
        socket.onclose = () => {
            showConnection(false);
            showStep(-1);
            setTimeout(connect, 1000);
        };
    }
    function showConnection(on) {
        const badge = $("connection");
        badge.textContent = on ? badge.dataset.on : badge.dataset.off;
        badge.className = on ? "badge bg-green text-green-fg" : "badge bg-red text-red-fg";
    }
    function send(t, values) {
        if (socket.readyState === WebSocket.OPEN) socket.send(JSON.stringify({ t, ...values }));
    }

    // ---- Anzeige ----
    // Ein gerade bedientes Element übernimmt kurz keine Werte vom Server. Sonst spränge ein
    // Regler beim Ziehen auf ältere Werte zurück.
    const held = new Map();
    let refresh = 0;
    function hold(element) {
        held.set(element, performance.now() + 300);
        clearTimeout(refresh);
        refresh = setTimeout(showState, 320);
    }
    const isFree = element => (held.get(element) || 0) < performance.now();
    function setValue(element, value) {
        if (isFree(element) && element.value !== String(value)) element.value = value;
    }
    function setPressed(element, on) {
        if (isFree(element)) element.setAttribute("aria-pressed", on);
    }

    function showState() {
        if (!state) return;
        setValue($("bpm"), state.bpm);
        $("bpm-value").value = $("bpm").value;
        setPressed($("record"), state.recording);
        if (document.activeElement !== $("base-note")) setValue($("base-note"), state.midiBaseNote);
        showNoteRange();
        if ($("midi-events")) $("midi-events").value = state.midiEvents;
        rows.forEach((row, t) => {
            const track = state.tracks[t];
            setValue(row.instrument, track.instrument);
            setValue(row.volume, track.volume);
            setPressed(row.mute, track.muted);
            row.cells.forEach((cell, s) => setPressed(cell, track.steps[s] === "x"));
            if (row.hits !== null && row.hits !== track.hits) flash(row);
            row.hits = track.hits;
        });
    }
    function showStep(next) {
        for (const [s, on] of [[step, false], [next, true]]) {
            if (s < 0) continue;
            heads[s].classList.toggle("now", on);
            for (const row of rows) row.cells[s].classList.toggle("now", on);
        }
        step = next;
    }
    function flash(row) {
        row.led.classList.add("on");
        clearTimeout(row.timer);
        row.timer = setTimeout(() => row.led.classList.remove("on"), 150);
    }
    const NOTES = ["C", "C#", "D", "D#", "E", "F", "F#", "G", "G#", "A", "A#", "B"];
    const noteName = n => NOTES[n % 12] + (Math.floor(n / 12) - 2);
    function showNoteRange() {
        const base = Number($("base-note").value);
        $("base-note-range").value = `${noteName(base)} – ${noteName(base + rows.length - 1)}`;
    }

    // ---- Eingaben ----
    function toggle(element) {
        const on = element.getAttribute("aria-pressed") !== "true";
        element.setAttribute("aria-pressed", on);
        hold(element);
        return on;
    }
    const toggleRecord = () => send("record", { on: toggle($("record")) });

    $("play").onclick = () => send("play");
    $("stop").onclick = () => send("stop");
    $("record").onclick = toggleRecord;
    $("bpm").oninput = e => {
        hold(e.target);
        $("bpm-value").value = e.target.value;
        send("bpm", { value: Number(e.target.value) });
    };
    $("base-note").onchange = e => {
        const input = e.target;
        const note = Math.min(Number(input.max), Math.max(0, Math.round(Number(input.value) || 0)));
        input.value = note;
        hold(input);
        showNoteRange();
        send("baseNote", { value: note });
    };
    for (const row of rows) {
        const { track, cells } = row;
        cells.forEach((cell, s) => {
            cell.onclick = () => send("step", { track, step: s, on: toggle(cell) });
            cell.onfocus = () => {
                document.querySelector('.cell[tabindex="0"]').tabIndex = -1;
                cell.tabIndex = 0;
            };
            cell.onkeydown = e => moveFocus(e, track, s);
        });
        row.mute.onclick = () => send("mute", { track, on: toggle(row.mute) });
        row.volume.oninput = () => {
            hold(row.volume);
            send("volume", { track, value: Number(row.volume.value) });
        };
        row.instrument.onchange = () => {
            hold(row.instrument);
            send("instrument", { track, value: Number(row.instrument.value) });
        };
    }
    function moveFocus(e, track, s) {
        const moves = { ArrowLeft: [0, -1], ArrowRight: [0, 1], ArrowUp: [-1, 0], ArrowDown: [1, 0] };
        const move = moves[e.key];
        if (!move || e.ctrlKey || e.altKey || e.metaKey) return;
        e.preventDefault();
        const next = rows[track + move[0]]?.cells[s + move[1]];
        if (next) next.focus();
    }

    // ---- Tastenkürzel ----
    document.addEventListener("keydown", e => {
        const ctrl = e.ctrlKey && !e.altKey, digit = /^Digit([1-8])$/.exec(e.code);
        let action;
        if (e.key === "F1") action = () => $("help-link").click();
        else if (ctrl && e.code === "Space") action = () => send(state?.playing ? "stop" : "play");
        else if (ctrl && e.key.toLowerCase() === "r") action = toggleRecord;
        else if (ctrl && e.key.toLowerCase() === "s") action = () => $("save").click();
        // AltGr meldet sich als Strg+Alt und schreibt Sonderzeichen
        else if (e.altKey && !e.ctrlKey && digit) action = () => send("trigger", { track: Number(digit[1]) - 1 });
        if (!action) return;
        e.preventDefault();
        if (!e.repeat) action();
    }, true);

    // ---- Patterns und Text ----
    if (!desktop)
        $("export").addEventListener("click", e => {
            e.currentTarget.href = "/export?name=" + encodeURIComponent($("pattern-name").value);
        });
    $("copy").onclick = async () => {
        const area = $("pattern-text");
        try { await navigator.clipboard.writeText(area.value); }
        catch { // ohne HTTPS auf anderen Rechnern oder im Fenster gesperrt
            area.select();
            document.execCommand("copy");
        }
        $("status").textContent = $("copy").dataset.done;
    };

    // ---- Fenstergröße für den nächsten Start ----
    if (desktop) {
        let timer = 0;
        addEventListener("resize", () => {
            clearTimeout(timer);
            timer = setTimeout(() => send("window", { width: innerWidth, height: innerHeight }), 300);
        });
    }

    showNoteRange();
    connect();
}
