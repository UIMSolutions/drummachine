/// Feste Größen der Drum Machine.
module uim.drummachine.domain.types.limits;

enum TRACKS = 8;
enum STEPS = 16;
enum SAMPLE_RATE = 44_100;
enum MIN_BPM = 60;
enum MAX_BPM = 200;
enum DEFAULT_BPM = 120;

int clampBpm(int v) pure nothrow @nogc @safe
{
    return v < MIN_BPM ? MIN_BPM : (v > MAX_BPM ? MAX_BPM : v);
}
