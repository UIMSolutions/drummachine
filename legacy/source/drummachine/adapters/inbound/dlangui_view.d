/// Inbound-Adapter: grafische Oberfläche mit dlangui. Kennt nur den DrumMachineService.
module drummachine.adapters.inbound.dlangui_view;

import dlangui;
import std.conv : to;
import std.algorithm : map;
import std.array : array;
import drummachine.application.drum_machine_service : DrumMachineService;
import drummachine.domain.model : TRACKS, STEPS, MIN_BPM, MAX_BPM, PatternData, trackNames;

final class DrumMachineView
{
    private DrumMachineService svc;
    private Window window;
    private Button[STEPS][TRACKS] cellButtons;
    private TextWidget[STEPS] heads;
    private TextWidget status;
    private TextWidget bpmLabel;
    private SliderWidget bpmSlider;
    private EditLine nameEdit;
    private EditBox textBox;
    private StringListWidget list;
    private string[] knownNames;
    private int lastShown = -2;

    this(DrumMachineService svc)
    {
        this.svc = svc;
    }

    void show()
    {
        window = Platform.instance.createWindow("D Drum Machine", null,
                WindowFlag.Resizable, 1150, 780);

        status = new TextWidget(null, ""d);
        bpmLabel = new TextWidget(null, "BPM: 120"d);
        bpmSlider = new SliderWidget(null);
        nameEdit = new EditLine("NAME", "pattern1"d);
        textBox = new EditBox("TXT", ""d);
        list = new StringListWidget("LIST");

        auto root = new VerticalLayout();
        root.padding(10);
        root.layoutWidth = FILL_PARENT;

        root.addChild(buildTransport());
        root.addChild(buildPlayheadRow());
        foreach (t; 0 .. TRACKS)
            root.addChild(buildTrackRow(t));
        root.addChild(buildManagementBar());
        root.addChild(buildLowerPane());
        root.addChild(status);

        syncFromModel(svc.snapshot());
        refreshList();

        window.setTimer(30, delegate bool() {
            updatePlayhead();
            return true;
        });

        window.mainWidget = root;
        window.show();
    }

    // ---------- Aufbau ----------

    private Widget buildTransport()
    {
        auto bar = new HorizontalLayout();
        auto playBtn = new Button(null, "Play"d);
        auto stopBtn = new Button(null, "Stop"d);
        bpmSlider.setRange(MIN_BPM, MAX_BPM);
        bpmSlider.position = svc.bpm;
        bpmSlider.minWidth = 250;
        bpmSlider.scrollEvent = delegate(AbstractSlider s, ScrollEvent e) {
            svc.setBpm(s.position);
            bpmLabel.text = ("BPM: " ~ s.position.to!string).to!dstring;
            return true;
        };
        playBtn.click = delegate(Widget w) { svc.play(); return true; };
        stopBtn.click = delegate(Widget w) { svc.stop(); return true; };
        bar.addChild(playBtn);
        bar.addChild(stopBtn);
        bar.addChild(bpmLabel);
        bar.addChild(bpmSlider);
        return bar;
    }

    private Widget buildPlayheadRow()
    {
        auto row = new HorizontalLayout();
        auto spacer = new TextWidget(null, "       "d);
        spacer.minWidth = 70;
        row.addChild(spacer);
        foreach (s; 0 .. STEPS)
        {
            heads[s] = new TextWidget(null, "●"d);
            heads[s].minWidth = 40;
            heads[s].textColor = 0x555555;
            row.addChild(heads[s]);
        }
        return row;
    }

    private Widget buildTrackRow(int t)
    {
        auto row = new HorizontalLayout();
        auto label = new TextWidget(null, trackNames[t].to!dstring);
        label.minWidth = 70;
        row.addChild(label);

        foreach (s; 0 .. STEPS)
        {
            auto b = new Button(null, " "d);
            b.checkable = true;
            b.minWidth = 40;
            b.minHeight = 40;
            int tt = t, ss = s;
            b.checkChange = delegate(Widget w, bool checked) {
                svc.setStep(tt, ss, checked);
                return true;
            };
            cellButtons[t][s] = b;
            row.addChild(b);
        }

        auto muteBtn = new Button(null, "M"d);
        muteBtn.checkable = true;
        muteBtn.checked = svc.isMuted(t);
        int tr = t;
        muteBtn.checkChange = delegate(Widget w, bool checked) {
            svc.setMuted(tr, checked);
            return true;
        };
        auto volSlider = new SliderWidget(null);
        volSlider.setRange(0, 100);
        volSlider.position = svc.volume(t);
        volSlider.minWidth = 110;
        volSlider.scrollEvent = delegate(AbstractSlider sl, ScrollEvent e) {
            svc.setVolume(tr, sl.position);
            return true;
        };
        row.addChild(muteBtn);
        row.addChild(volSlider);
        return row;
    }

    private Widget buildManagementBar()
    {
        auto bar = new HorizontalLayout();
        nameEdit.minWidth = 200;
        auto saveBtn = new Button(null, "Speichern"d);
        auto deleteBtn = new Button(null, "Löschen"d);
        auto clearBtn = new Button(null, "Leeren"d);
        auto wavBtn = new Button(null, "WAV exportieren"d);
        bar.addChild(new TextWidget(null, "Name:"d));
        bar.addChild(nameEdit);
        bar.addChild(saveBtn);
        bar.addChild(deleteBtn);
        bar.addChild(clearBtn);
        bar.addChild(wavBtn);

        saveBtn.click = delegate(Widget w) {
            return safely({
                auto n = svc.savePattern(nameEdit.text.to!string);
                refreshList();
                setStatus("Gespeichert: " ~ n);
            });
        };
        deleteBtn.click = delegate(Widget w) {
            return safely({
                auto n = nameEdit.text.to!string;
                svc.deletePattern(n);
                refreshList();
                setStatus("Gelöscht: " ~ n);
            });
        };
        clearBtn.click = delegate(Widget w) {
            return safely({
                svc.clear();
                syncFromModel(svc.snapshot());
                setStatus("Raster geleert");
            });
        };
        wavBtn.click = delegate(Widget w) {
            return safely({
                auto path = svc.exportWav(nameEdit.text.to!string, 4);
                setStatus("WAV geschrieben: " ~ path);
            });
        };
        return bar;
    }

    private Widget buildLowerPane()
    {
        auto lower = new HorizontalLayout();
        lower.layoutWidth = FILL_PARENT;
        lower.layoutHeight = FILL_PARENT;

        list.minWidth = 220;
        list.minHeight = 150;
        list.itemClick = delegate(Widget src, int index) {
            return safely({
                if (index < 0 || index >= cast(int) knownNames.length)
                    return;
                auto n = knownNames[index];
                auto d = svc.loadPattern(n);
                syncFromModel(d);
                nameEdit.text = n.to!dstring;
                textBox.text = svc.patternText().to!dstring;
                setStatus("Geladen: " ~ n);
            });
        };
        lower.addChild(list);

        auto right = new VerticalLayout();
        right.layoutWidth = FILL_PARENT;
        right.layoutHeight = FILL_PARENT;
        textBox.minHeight = 110;
        textBox.layoutWidth = FILL_PARENT;
        textBox.layoutHeight = FILL_PARENT;
        textBox.text = svc.patternText().to!dstring;

        auto textBar = new HorizontalLayout();
        auto toTextBtn = new Button(null, "Raster → Text"d);
        auto fromTextBtn = new Button(null, "Text → Raster"d);
        auto copyBtn = new Button(null, "Text kopieren"d);
        textBar.addChild(toTextBtn);
        textBar.addChild(fromTextBtn);
        textBar.addChild(copyBtn);
        right.addChild(textBar);
        right.addChild(textBox);
        lower.addChild(right);

        toTextBtn.click = delegate(Widget w) {
            textBox.text = svc.patternText().to!dstring;
            setStatus("Text aus Raster erzeugt");
            return true;
        };
        fromTextBtn.click = delegate(Widget w) {
            return safely({
                svc.applyText(textBox.text.to!string);
                syncFromModel(svc.snapshot());
                setStatus("Raster aus Text übernommen");
            });
        };
        copyBtn.click = delegate(Widget w) {
            Platform.instance.setClipboardText(textBox.text);
            setStatus("Text in die Zwischenablage kopiert");
            return true;
        };
        return lower;
    }

    // ---------- Hilfsfunktionen ----------

    private bool safely(void delegate() action)
    {
        try
            action();
        catch (Exception e)
            setStatus(e.msg);
        return true;
    }

    private void setStatus(string s)
    {
        status.text = s.to!dstring;
    }

    private void syncFromModel(PatternData d)
    {
        bpmSlider.position = d.bpm;
        bpmLabel.text = ("BPM: " ~ d.bpm.to!string).to!dstring;
        foreach (t; 0 .. TRACKS)
            foreach (s; 0 .. STEPS)
                cellButtons[t][s].checked = d.cells[t][s];
    }

    private void refreshList()
    {
        knownNames = svc.listPatterns();
        list.items = knownNames.map!(n => n.to!dstring).array;
    }

    private void updatePlayhead()
    {
        int cur = svc.currentStep();
        if (cur != lastShown)
        {
            foreach (s; 0 .. STEPS)
                heads[s].textColor = (s == cur) ? 0xFF8800 : 0x555555;
            lastShown = cur;
            window.invalidate();
        }
    }
}
