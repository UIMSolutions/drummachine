/// Technischer Client: MIDI-Eingang über den ALSA-Sequencer (Linux).
/// libasound wird zur Laufzeit geladen; fehlt sie, bleibt MIDI einfach aus.
/// Legt den Port "D Drum Machine:MIDI In" an (auch per `aconnect` verbindbar)
/// und verbindet sich beim Start automatisch mit allen Hardware-Quellen.
module uim.drummachine.infrastructure.clients.alsa_midi_input;

import core.sys.posix.dlfcn : dlopen, dlsym, RTLD_NOW;
import core.sys.posix.poll : pollfd, poll, POLLIN;
import core.thread : Thread;
import core.sync.mutex : Mutex;
import std.string : toStringz, fromStringz;
import uim.drummachine.ports.gateways.midi_input;

// ---- minimale ALSA-Sequencer-Schnittstelle ----

private struct SeqEvent
{
    ubyte type, flags, tag, queue;
    uint[2] time;
    ubyte srcClient, srcPort, dstClient, dstPort;
    ubyte[12] data;
}

static assert(SeqEvent.sizeof == 28);

private enum : int
{
    SND_SEQ_OPEN_INPUT = 2,
    SND_SEQ_NONBLOCK = 1,
}

private enum : int
{
    EV_NOTEON = 6,
    EV_NOTEOFF = 7,
    EV_CONTROLLER = 10,
    EV_START = 30,
    EV_CONTINUE = 31,
    EV_STOP = 32,
}

private enum : uint
{
    CAP_READ = 1 << 0,
    CAP_WRITE = 1 << 1,
    CAP_SUBS_READ = 1 << 5,
    CAP_SUBS_WRITE = 1 << 6,
    CAP_NO_EXPORT = 1 << 7,
    TYPE_MIDI_GENERIC = 1 << 1,
    TYPE_HARDWARE = 1 << 16,
    TYPE_APPLICATION = 1 << 20,
}

private struct Alsa
{
extern (C) nothrow @nogc:
    int function(void**, const(char)*, int, int) snd_seq_open;
    int function(void*) snd_seq_close;
    int function(void*, const(char)*) snd_seq_set_client_name;
    int function(void*) snd_seq_client_id;
    int function(void*, const(char)*, uint, uint) snd_seq_create_simple_port;
    int function(void*, SeqEvent**) snd_seq_event_input;
    int function(void*, short) snd_seq_poll_descriptors_count;
    int function(void*, pollfd*, uint, short) snd_seq_poll_descriptors;
    int function(void*, int, int, int) snd_seq_connect_from;
    int function(void*, int, int, int) snd_seq_disconnect_from;

    int function(void**) snd_seq_client_info_malloc;
    void function(void*) snd_seq_client_info_free;
    void function(void*, int) snd_seq_client_info_set_client;
    int function(const(void)*) snd_seq_client_info_get_client;
    const(char)* function(void*) snd_seq_client_info_get_name;
    int function(void*, void*) snd_seq_query_next_client;

    int function(void**) snd_seq_port_info_malloc;
    void function(void*) snd_seq_port_info_free;
    void function(void*, int) snd_seq_port_info_set_client;
    void function(void*, int) snd_seq_port_info_set_port;
    int function(const(void)*) snd_seq_port_info_get_port;
    uint function(const(void)*) snd_seq_port_info_get_capability;
    uint function(const(void)*) snd_seq_port_info_get_type;
    const(char)* function(const(void)*) snd_seq_port_info_get_name;
    int function(void*, void*) snd_seq_query_next_port;
}

private bool loadAlsa(ref Alsa a)
{
    auto lib = dlopen("libasound.so.2", RTLD_NOW);
    if (lib is null)
        return false;
    foreach (i, ref fn; a.tupleof)
    {
        enum name = __traits(identifier, Alsa.tupleof[i]);
        fn = cast(typeof(fn)) dlsym(lib, name);
        if (fn is null)
            return false;
    }
    return true;
}

// ---- Adapter ----

final class AlsaMidiInput : IMidiInput
{
    private Alsa a;
    private void* seq;
    private int myClient = -1;
    private int myPort = -1;
    private Mutex lock;
    private void delegate(MidiEvent) sink;
    private bool[long] connections; // von uns hergestellte Verbindungen (client<<8 | port)
    private Thread thread;

    this()
    {
        lock = new Mutex;
    }

    bool start(void delegate(MidiEvent) sink)
    {
        if (seq !is null)
            return true;
        if (!loadAlsa(a))
            return false;
        if (a.snd_seq_open(&seq, "default", SND_SEQ_OPEN_INPUT, SND_SEQ_NONBLOCK) < 0)
        {
            seq = null;
            return false;
        }
        a.snd_seq_set_client_name(seq, "D Drum Machine");
        myClient = a.snd_seq_client_id(seq);
        myPort = a.snd_seq_create_simple_port(seq, "MIDI In",
                CAP_WRITE | CAP_SUBS_WRITE, TYPE_MIDI_GENERIC | TYPE_APPLICATION);
        if (myPort < 0)
        {
            a.snd_seq_close(seq);
            seq = null;
            return false;
        }
        this.sink = sink;

        foreach (src; scan(true))
            connect(src.client, src.port);

        thread = new Thread(&run);
        thread.isDaemon = true;
        thread.start();
        return true;
    }

    MidiSource[] sources()
    {
        return seq is null ? [] : scan(false);
    }

    bool connect(int client, int port)
    {
        if (seq is null)
            return false;
        synchronized (lock)
        {
            if (a.snd_seq_connect_from(seq, myPort, client, port) < 0)
                return false;
            connections[key(client, port)] = true;
        }
        return true;
    }

    bool disconnect(int client, int port)
    {
        if (seq is null)
            return false;
        synchronized (lock)
        {
            connections.remove(key(client, port));
            return a.snd_seq_disconnect_from(seq, myPort, client, port) >= 0;
        }
    }

    private static long key(int client, int port)
    {
        return (cast(long) client << 8) | port;
    }

    /// Listet lesbare Quellen; `hardwareOnly` für die automatische Verbindung.
    private MidiSource[] scan(bool hardwareOnly)
    {
        MidiSource[] result;
        synchronized (lock)
        {
            void* cinfo, pinfo;
            a.snd_seq_client_info_malloc(&cinfo);
            a.snd_seq_port_info_malloc(&pinfo);
            scope (exit)
            {
                a.snd_seq_client_info_free(cinfo);
                a.snd_seq_port_info_free(pinfo);
            }

            a.snd_seq_client_info_set_client(cinfo, -1);
            while (a.snd_seq_query_next_client(seq, cinfo) >= 0)
            {
                immutable client = a.snd_seq_client_info_get_client(cinfo);
                if (client == 0 || client == myClient) // 0 = System (Timer/Announce)
                    continue;
                immutable cname = a.snd_seq_client_info_get_name(cinfo).fromStringz.idup;

                a.snd_seq_port_info_set_client(pinfo, client);
                a.snd_seq_port_info_set_port(pinfo, -1);
                while (a.snd_seq_query_next_port(seq, pinfo) >= 0)
                {
                    immutable caps = a.snd_seq_port_info_get_capability(pinfo);
                    immutable type = a.snd_seq_port_info_get_type(pinfo);
                    if ((caps & (CAP_READ | CAP_SUBS_READ)) != (CAP_READ | CAP_SUBS_READ)
                            || (caps & CAP_NO_EXPORT))
                        continue;
                    if (hardwareOnly && !(type & TYPE_HARDWARE))
                        continue;
                    immutable port = a.snd_seq_port_info_get_port(pinfo);
                    immutable pname = a.snd_seq_port_info_get_name(pinfo).fromStringz.idup;
                    result ~= MidiSource(client, port, cname ~ ": " ~ pname,
                            (key(client, port) in connections) !is null);
                }
            }
        }
        return result;
    }

    private void run()
    {
        pollfd[] fds;
        synchronized (lock)
        {
            fds.length = a.snd_seq_poll_descriptors_count(seq, POLLIN);
            a.snd_seq_poll_descriptors(seq, fds.ptr, cast(uint) fds.length, POLLIN);
        }

        while (true)
        {
            if (poll(fds.ptr, fds.length, 200) <= 0)
                continue;
            while (true)
            {
                MidiEvent e;
                bool have;
                synchronized (lock)
                {
                    SeqEvent* ev;
                    if (a.snd_seq_event_input(seq, &ev) < 0) // -EAGAIN: leer
                        break;
                    if (ev !is null)
                        have = decode(*ev, e);
                }
                if (have)
                {
                    try
                        sink(e);
                    catch (Exception)
                    {
                    }
                }
            }
        }
    }

    private static bool decode(ref const SeqEvent ev, out MidiEvent e)
    {
        switch (ev.type)
        {
        case EV_NOTEON:
        case EV_NOTEOFF:
            e.kind = ev.type == EV_NOTEON ? MidiEvent.Kind.noteOn : MidiEvent.Kind.noteOff;
            e.channel = ev.data[0];
            e.data1 = ev.data[1];
            e.data2 = ev.data[2];
            return true;
        case EV_CONTROLLER:
            e.kind = MidiEvent.Kind.controller;
            e.channel = ev.data[0];
            e.data1 = *cast(const(uint)*)&ev.data[4];
            e.data2 = *cast(const(int)*)&ev.data[8];
            return true;
        case EV_START:
            e.kind = MidiEvent.Kind.start;
            return true;
        case EV_CONTINUE:
            e.kind = MidiEvent.Kind.continue_;
            return true;
        case EV_STOP:
            e.kind = MidiEvent.Kind.stop;
            return true;
        default:
            return false;
        }
    }
}
