module uim.drummachine.domain.tests.pattern_text_test;

version (unittest):

import uim.drummachine.domain.entities.stored_pattern : sanitizeName;
import uim.drummachine.domain.services.pattern_text;
import uim.drummachine.domain.types.instruments;
import uim.drummachine.domain.types.limits;
import uim.drummachine.domain.types.pattern_data;

unittest // Rundreise mit getauschten Instrumenten
{
    PatternData d;
    d.bpm = 99;
    d.instruments[0] = instrumentIndex("Kick-808");
    d.instruments[3] = instrumentIndex("Kick-808"); // doppelt erlaubt
    d.cells[3][5] = true;
    assert(fromText(toText(d)) == d);
}

unittest // altes, kurzes Format bleibt lesbar
{
    auto d = fromText("bpm=130\nKick=x...\nSnare=....x\n");
    assert(d.bpm == 130);
    assert(d.instruments == defaultInstruments);
    assert(d.cells[0][0] && d.cells[1][4]);
}

unittest // Unsinn wird übergangen oder begrenzt
{
    auto d = fromText("bpm=9999\nTuba=xxxx\nohne Gleichheitszeichen\nKick=" ~ "xxxxxxxxxxxxxxxxxxxxxxxx");
    assert(d.bpm == MAX_BPM);
    assert(d.cells[0][STEPS - 1]);
    assert(fromText("bpm=abc").bpm == DEFAULT_BPM);
}

unittest // Namen können keine Pfade sein
{
    assert(sanitizeName("../my pattern!") == "mypattern");
    assert(sanitizeName("groove_2-b") == "groove_2-b");
    assert(sanitizeName("日本") == "");
}
