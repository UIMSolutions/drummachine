/// Inbound-Adapter: grafische Oberfläche mit GtkD (GTK 3). Kennt nur den DrumMachineService.
/// Texte kommen aus `i18n` (Englisch Standard, Deutsch wählbar); Einstellungen werden
/// über den Service lokal gespeichert.
module drummachine.adapters.inbound.gtk_view;

import std.conv : to;
import std.format : format;

import gtk.MainWindow;
import gtk.Widget;
import gtk.Box;
import gtk.Button;
import gtk.ToggleButton;
import gtk.Label;
import gtk.Scale;
import gtk.Range;
import gtk.SpinButton;
import gtk.ComboBoxText;
import gtk.Entry;
import gtk.TextView;
import gtk.TextIter;
import gtk.ScrolledWindow;
import gtk.ListBox;
import gtk.ListBoxRow;
import gtk.Clipboard;
import gtk.Dialog;
import gdk.Atom : intern;
import gdk.Event : Event;
import gdk.Keysyms : GdkKeysyms;
import gdk.c.types : GdkEventKey, GdkModifierType;
import glib.Timeout;
import glib.Idle;
import gtk.c.types : GtkOrientation, GtkPolicyType, GtkAlign, GtkDialogFlags, GtkResponseType;
import pango.c.types : PangoWrapMode;

import drummachine.application.drum_machine_service : DrumMachineService;
import drummachine.application.ports : MidiSource;
import drummachine.application.settings : Settings;
import drummachine.domain.model : TRACKS, STEPS, MIN_BPM, MAX_BPM, PatternData;
import drummachine.adapters.inbound.i18n;

final class DrumMachineView
{
    private DrumMachineService svc;
    private Settings settings;
    private immutable(Texts)* tr;
    private bool midiAvailable;

    private MainWindow window;
    private Box root;
    private ToggleButton[STEPS][TRACKS] cellButtons;
    private ComboBoxText[TRACKS] instCombos;
    private ToggleButton[TRACKS] muteButtons;
    private Scale[TRACKS] volSliders;
    private Label[TRACKS] hitLeds;
    private Label[STEPS] heads;
    private Label status;
    private Label bpmLabel;
    private Scale bpmSlider;
    private ToggleButton recBtn;
    private Entry nameEdit;
    private TextView textBox;
    private ListBox list;
    private ComboBoxText midiCombo;
    private Label midiInfo;
    private Label baseNoteLabel;

    private MidiSource[] midiSources;
    private string[] knownNames;
    private int lastShown = -2;
    private int lastMidiCount = 0;
    private int[TRACKS] ledTicks;
    private bool syncing; // true, während die Anzeige aus dem Modell gesetzt wird
    private Timeout uiTimer;
    private Idle pendingRebuild;

    this(DrumMachineService svc, Settings settings)
    {
        this.svc = svc;
        this.settings = settings;
        this.tr = &textsFor(settings.language);
    }

    void show(bool midiAvailable)
    {
        this.midiAvailable = midiAvailable;
        window = new MainWindow("D Drum Machine");
        window.setDefaultSize(settings.windowWidth, settings.windowHeight);
        window.addOnKeyPress(&onKeyPress);
        window.addOnDelete(delegate bool(Event e, Widget w) {
            persistSettings();
            return false; // Fenster normal schließen
        });

        buildUi(settings.lastPattern, null);
        setStatus(tr.startHint);

        uiTimer = new Timeout(30, delegate bool() {
            updatePlayhead();
            updateMidiActivity();
            syncFromModel(svc.snapshot()); // Änderungen per MIDI/Aufnahme anzeigen
            return true;
        });

        window.showAll();
    }

    // ---------- Aufbau ----------

    /// Baut die komplette Oberfläche in der aktuellen Sprache auf.
    private void buildUi(string patternName, string text)
    {
        status = new Label("");
        status.setHalign(GtkAlign.START);
        bpmLabel = new Label("BPM: " ~ svc.bpm.to!string);
        nameEdit = new Entry(patternName);
        textBox = new TextView();
        textBox.setMonospace(true);
        list = new ListBox();
        lastShown = -2;

        root = new Box(GtkOrientation.VERTICAL, 4);
        root.setBorderWidth(10);
        root.packStart(buildTransport(), false, false, 0);
        root.packStart(buildMidiBar(), false, false, 0);
        root.packStart(buildPlayheadRow(), false, false, 0);
        foreach (t; 0 .. TRACKS)
            root.packStart(buildTrackRow(t), false, false, 0);
        root.packStart(buildManagementBar(), false, false, 4);
        root.packStart(buildLowerPane(), true, true, 0);
        root.packStart(status, false, false, 0);

        setText(text !is null ? text : svc.patternText());
        syncFromModel(svc.snapshot());
        refreshList();
        refreshMidiSources();
        window.add(root);
    }

    /// Sprachwechsel: Oberfläche neu aufbauen, Eingaben (Name, Text) behalten.
    private void switchLanguage(string lang)
    {
        if (lang == settings.language)
            return;
        settings.language = lang;
        tr = &textsFor(lang);
        persistSettings();

        // nicht innerhalb des Signals der Sprachauswahl abreißen, sondern gleich danach
        pendingRebuild = new Idle(delegate bool() {
            auto name = nameEdit.getText();
            auto text = getText();
            window.remove(root);
            root.destroy();
            buildUi(name, text);
            window.showAll();
            setStatus(tr.languageChanged);
            return false;
        });
    }

    private Widget buildTransport()
    {
        auto bar = new Box(GtkOrientation.HORIZONTAL, 6);
        auto playBtn = new Button(tr.play);
        auto stopBtn = new Button(tr.stop);
        auto helpBtn = new Button(tr.help);
        helpBtn.setTooltipText(tr.helpTip);
        helpBtn.addOnClicked(delegate(Button b) { showHelp(); });
        playBtn.setTooltipText(tr.playTip);
        stopBtn.setTooltipText(tr.stopTip);
        recBtn = new ToggleButton(tr.record);
        recBtn.setTooltipText(tr.recordTip);
        bpmSlider = new Scale(GtkOrientation.HORIZONTAL, MIN_BPM, MAX_BPM, 1);
        bpmSlider.setDrawValue(false);
        bpmSlider.setValue(svc.bpm);
        bpmSlider.setSizeRequest(250, -1);
        bpmSlider.addOnValueChanged(delegate(Range r) {
            int v = cast(int) r.getValue();
            svc.setBpm(v);
            bpmLabel.setText("BPM: " ~ v.to!string);
        });
        playBtn.addOnClicked(delegate(Button b) { svc.play(); });
        stopBtn.addOnClicked(delegate(Button b) { svc.stop(); });
        recBtn.addOnToggled(delegate(ToggleButton tb) {
            if (!syncing)
                svc.setRecording(tb.getActive());
        });

        auto langCombo = new ComboBoxText(false);
        foreach (i, l; languages)
        {
            langCombo.appendText(l[1]);
            if (l[0] == settings.language)
                langCombo.setActive(cast(int) i);
        }
        langCombo.addOnChanged(delegate(ComboBoxText cb) {
            auto i = cb.getActive();
            if (i >= 0 && i < cast(int) languages.length)
                switchLanguage(languages[i][0]);
        });

        bar.packStart(playBtn, false, false, 0);
        bar.packStart(stopBtn, false, false, 0);
        bar.packStart(recBtn, false, false, 0);
        bar.packStart(bpmLabel, false, false, 0);
        bar.packStart(bpmSlider, false, false, 0);
        bar.packEnd(helpBtn, false, false, 0);
        bar.packEnd(langCombo, false, false, 0);
        bar.packEnd(new Label(tr.languageLabel), false, false, 0);
        return bar;
    }

    private Widget buildMidiBar()
    {
        auto bar = new Box(GtkOrientation.HORIZONTAL, 6);
        midiCombo = new ComboBoxText(false);
        midiCombo.setSizeRequest(320, -1);
        auto refreshBtn = new Button("↻");
        refreshBtn.setTooltipText(tr.refreshTip);
        auto connectBtn = new Button(tr.connect);
        auto disconnectBtn = new Button(tr.disconnect);

        auto baseSpin = new SpinButton(0, 120, 1);
        baseSpin.setValue(svc.midiBaseNote());
        baseSpin.setTooltipText(tr.baseNoteTip);
        baseNoteLabel = new Label("");
        updateBaseNoteLabel(svc.midiBaseNote());
        baseSpin.addOnValueChanged(delegate(SpinButton sb) {
            svc.setMidiBaseNote(sb.getValueAsInt());
            updateBaseNoteLabel(svc.midiBaseNote());
            persistSettings();
        });

        midiInfo = new Label(midiAvailable ? "" : tr.midiUnavailable);
        midiInfo.setTooltipText(tr.midiInfoTip);
        lastMidiCount = -1; // Zähler nach Neuaufbau wieder anzeigen

        refreshBtn.addOnClicked(delegate(Button b) { refreshMidiSources(); });
        connectBtn.addOnClicked(delegate(Button b) {
            auto i = midiCombo.getActive();
            if (i < 0 || i >= cast(int) midiSources.length)
                return;
            auto src = midiSources[i];
            setStatus(format(svc.connectMidi(src.client, src.port)
                    ? tr.midiConnected : tr.midiConnectFailed, src.name));
            refreshMidiSources(i);
        });
        disconnectBtn.addOnClicked(delegate(Button b) {
            auto i = midiCombo.getActive();
            if (i < 0 || i >= cast(int) midiSources.length)
                return;
            auto src = midiSources[i];
            svc.disconnectMidi(src.client, src.port);
            setStatus(format(tr.midiDisconnected, src.name));
            refreshMidiSources(i);
        });

        bar.packStart(new Label("MIDI:"), false, false, 0);
        bar.packStart(midiCombo, false, false, 0);
        bar.packStart(refreshBtn, false, false, 0);
        bar.packStart(connectBtn, false, false, 0);
        bar.packStart(disconnectBtn, false, false, 0);
        bar.packStart(new Label(tr.baseNote), false, false, 6);
        bar.packStart(baseSpin, false, false, 0);
        bar.packStart(baseNoteLabel, false, false, 0);
        bar.packStart(midiInfo, false, false, 6);

        if (!midiAvailable)
            foreach (w; [cast(Widget) midiCombo, refreshBtn, connectBtn, disconnectBtn])
                w.setSensitive(false);
        return bar;
    }

    private Widget buildPlayheadRow()
    {
        auto row = new Box(GtkOrientation.HORIZONTAL, 2);
        auto spacer = new Label("");
        spacer.setSizeRequest(150, -1);
        row.packStart(spacer, false, false, 0);
        foreach (s; 0 .. STEPS)
        {
            heads[s] = new Label("");
            heads[s].setSizeRequest(40, -1);
            setHead(s, false);
            row.packStart(heads[s], false, false, 0);
        }
        return row;
    }

    private Widget buildTrackRow(int t)
    {
        auto row = new Box(GtkOrientation.HORIZONTAL, 2);

        hitLeds[t] = new Label("");
        hitLeds[t].setSizeRequest(14, -1);
        setLed(t, false);
        row.packStart(hitLeds[t], false, false, 0);

        auto combo = new ComboBoxText(false);
        foreach (name; svc.instruments())
            combo.appendText(name);
        combo.setActive(svc.instrument(t));
        combo.setSizeRequest(130, -1);
        combo.setTooltipText(tr.instrumentTip);
        combo.addOnChanged(instrumentChanged(t));
        instCombos[t] = combo;
        row.packStart(combo, false, false, 0);

        foreach (s; 0 .. STEPS)
        {
            auto b = new ToggleButton();
            b.setSizeRequest(40, 40);
            b.setTooltipText(format(tr.cellTip, t + 1, s + 1));
            // Handler über eigene Funktion erzeugen: Closures direkt in der Schleife
            // würden sich in D die Schleifenvariablen teilen (alle Felder → letzter Step).
            b.addOnToggled(cellToggled(t, s));
            cellButtons[t][s] = b;
            row.packStart(b, false, false, 0);
        }

        auto muteBtn = new ToggleButton("M");
        muteBtn.setActive(svc.isMuted(t));
        muteBtn.setTooltipText(tr.muteTip);
        muteBtn.addOnToggled(muteToggled(t));
        auto volSlider = new Scale(GtkOrientation.HORIZONTAL, 0, 100, 1);
        volSlider.setDrawValue(false);
        volSlider.setValue(svc.volume(t));
        volSlider.setSizeRequest(110, -1);
        volSlider.setTooltipText(tr.volumeTip);
        volSlider.addOnValueChanged(volumeChanged(t));
        muteButtons[t] = muteBtn;
        volSliders[t] = volSlider;
        row.packStart(muteBtn, false, false, 6);
        row.packStart(volSlider, false, false, 0);
        return row;
    }

    private void delegate(ToggleButton) cellToggled(int track, int step)
    {
        return delegate(ToggleButton tb) {
            if (!syncing)
                svc.setStep(track, step, tb.getActive());
        };
    }

    private void delegate(ToggleButton) muteToggled(int track)
    {
        return delegate(ToggleButton tb) {
            if (!syncing)
                svc.setMuted(track, tb.getActive());
        };
    }

    private void delegate(Range) volumeChanged(int track)
    {
        return delegate(Range r) {
            if (!syncing)
                svc.setVolume(track, cast(int) r.getValue());
        };
    }

    private void delegate(ComboBoxText) instrumentChanged(int track)
    {
        return delegate(ComboBoxText cb) {
            if (syncing)
                return;
            auto i = cb.getActive();
            if (i < 0)
                return;
            safely({
                svc.setInstrument(track, i);
                svc.trigger(track); // Vorhören
            });
        };
    }

    private Widget buildManagementBar()
    {
        auto bar = new Box(GtkOrientation.HORIZONTAL, 6);
        nameEdit.setSizeRequest(200, -1);
        auto saveBtn = new Button(tr.save);
        auto deleteBtn = new Button(tr.delete_);
        auto clearBtn = new Button(tr.clear);
        auto wavBtn = new Button(tr.exportWav);
        bar.packStart(new Label(tr.name), false, false, 0);
        bar.packStart(nameEdit, false, false, 0);
        bar.packStart(saveBtn, false, false, 0);
        bar.packStart(deleteBtn, false, false, 0);
        bar.packStart(clearBtn, false, false, 0);
        bar.packStart(wavBtn, false, false, 0);

        saveBtn.setTooltipText(tr.saveTip);
        saveBtn.addOnClicked(delegate(Button b) { saveCurrent(); });
        deleteBtn.addOnClicked(delegate(Button b) {
            safely({
                auto n = nameEdit.getText();
                svc.deletePattern(n);
                refreshList();
                setStatus(format(tr.statusDeleted, n));
            });
        });
        clearBtn.addOnClicked(delegate(Button b) {
            safely({
                svc.clear();
                syncFromModel(svc.snapshot());
                setStatus(tr.statusCleared);
            });
        });
        wavBtn.addOnClicked(delegate(Button b) {
            safely({
                auto path = svc.exportWav(nameEdit.getText(), 4);
                setStatus(format(tr.statusWavWritten, path));
            });
        });
        return bar;
    }

    private Widget buildLowerPane()
    {
        auto lower = new Box(GtkOrientation.HORIZONTAL, 6);

        auto listScroll = new ScrolledWindow();
        listScroll.setPolicy(GtkPolicyType.NEVER, GtkPolicyType.AUTOMATIC);
        listScroll.setSizeRequest(220, 150);
        listScroll.add(list);
        list.addOnRowActivated(delegate(ListBoxRow row, ListBox lb) {
            safely({
                int index = row.getIndex();
                if (index < 0 || index >= cast(int) knownNames.length)
                    return;
                auto n = knownNames[index];
                auto d = svc.loadPattern(n);
                syncFromModel(d);
                nameEdit.setText(n);
                setText(svc.patternText());
                setStatus(format(tr.statusLoaded, n));
                settings.lastPattern = n;
                persistSettings();
            });
        });
        lower.packStart(listScroll, false, false, 0);

        auto right = new Box(GtkOrientation.VERTICAL, 4);
        auto textScroll = new ScrolledWindow();
        textScroll.setSizeRequest(-1, 110);
        textScroll.add(textBox);

        auto textBar = new Box(GtkOrientation.HORIZONTAL, 6);
        auto toTextBtn = new Button(tr.gridToText);
        auto fromTextBtn = new Button(tr.textToGrid);
        auto copyBtn = new Button(tr.copyText);
        textBar.packStart(toTextBtn, false, false, 0);
        textBar.packStart(fromTextBtn, false, false, 0);
        textBar.packStart(copyBtn, false, false, 0);
        right.packStart(textBar, false, false, 0);
        right.packStart(textScroll, true, true, 0);
        lower.packStart(right, true, true, 0);

        toTextBtn.addOnClicked(delegate(Button b) {
            setText(svc.patternText());
            setStatus(tr.statusTextFromGrid);
        });
        fromTextBtn.addOnClicked(delegate(Button b) {
            safely({
                svc.applyText(getText());
                syncFromModel(svc.snapshot());
                setStatus(tr.statusGridFromText);
            });
        });
        copyBtn.addOnClicked(delegate(Button b) {
            Clipboard.get(intern("CLIPBOARD", false)).setText(getText(), -1);
            setStatus(tr.statusCopied);
        });
        return lower;
    }

    // ---------- Tastenkürzel ----------

    /// Globale Kürzel. Einfache Tasten (Leertaste, Pfeile, Tab) bleiben GTK überlassen,
    /// damit Zellen und Eingabefelder normal per Tastatur bedienbar sind.
    private bool onKeyPress(GdkEventKey* e, Widget w)
    {
        immutable ctrl = (e.state & GdkModifierType.CONTROL_MASK) != 0;
        immutable alt = (e.state & GdkModifierType.MOD1_MASK) != 0;
        immutable k = e.keyval;

        if (k == GdkKeysyms.GDK_F1)
        {
            showHelp();
            return true;
        }
        if (ctrl && k == GdkKeysyms.GDK_space)
        {
            if (svc.currentStep() >= 0)
                svc.stop();
            else
                svc.play();
            return true;
        }
        if (ctrl && (k == GdkKeysyms.GDK_r || k == GdkKeysyms.GDK_R))
        {
            recBtn.setActive(!recBtn.getActive());
            return true;
        }
        if (ctrl && (k == GdkKeysyms.GDK_s || k == GdkKeysyms.GDK_S))
        {
            saveCurrent();
            return true;
        }
        if (alt && k >= GdkKeysyms.GDK_1 && k < GdkKeysyms.GDK_1 + TRACKS)
        {
            immutable t = cast(int)(k - GdkKeysyms.GDK_1);
            svc.trigger(t); // live anspielen (bei Aufnahme + Play ins Raster)
            flashLed(t);
            return true;
        }
        return false;
    }

    // ---------- Hilfe ----------

    private void showHelp()
    {
        auto dlg = new Dialog(tr.helpTitle, window,
                GtkDialogFlags.MODAL | GtkDialogFlags.DESTROY_WITH_PARENT,
                [tr.close], [GtkResponseType.CLOSE]);
        dlg.setDefaultSize(640, 600);

        auto label = new Label("");
        label.setMarkup(tr.helpMarkup(svc.midiBaseNote()));
        label.setLineWrap(true);
        label.setLineWrapMode(PangoWrapMode.WORD);
        label.setXalign(0);
        label.setYalign(0);
        label.setSelectable(true);
        label.setMarginStart(12);
        label.setMarginEnd(12);
        label.setMarginTop(8);
        label.setMarginBottom(8);

        auto scroll = new ScrolledWindow();
        scroll.setPolicy(GtkPolicyType.NEVER, GtkPolicyType.AUTOMATIC);
        scroll.add(label);
        dlg.getContentArea().packStart(scroll, true, true, 0);
        dlg.showAll();
        dlg.run();
        dlg.destroy();
    }

    // ---------- Einstellungen ----------

    /// Speichert Sprache, Fenstergröße, Pattern-Name sowie (über den Service) Mixer und MIDI.
    private void persistSettings()
    {
        if (window !is null)
        {
            int w, h;
            window.getSize(w, h);
            if (w > 0 && h > 0)
            {
                settings.windowWidth = w;
                settings.windowHeight = h;
            }
        }
        if (nameEdit !is null && nameEdit.getText().length)
            settings.lastPattern = nameEdit.getText();
        try
            svc.saveSettings(settings);
        catch (Exception e)
            setStatus(e.msg);
    }

    // ---------- Hilfsfunktionen ----------

    private void saveCurrent()
    {
        safely({
            auto n = svc.savePattern(nameEdit.getText());
            refreshList();
            setStatus(format(tr.statusSaved, n));
            settings.lastPattern = n;
            persistSettings();
        });
    }

    private void flashLed(int t)
    {
        setLed(t, true);
        ledTicks[t] = 5; // ca. 150 ms
    }

    private void safely(void delegate() action)
    {
        try
            action();
        catch (Exception e)
            setStatus(errorText(*tr, e));
    }

    private void setStatus(string s)
    {
        if (status !is null)
            status.setText(s);
    }

    private string getText()
    {
        TextIter start, end;
        auto buf = textBox.getBuffer();
        buf.getBounds(start, end);
        return buf.getText(start, end, false);
    }

    private void setText(string s)
    {
        textBox.getBuffer().setText(s);
    }

    private void setHead(int s, bool active)
    {
        heads[s].setMarkup(active ? `<span foreground="#FF8800">●</span>`
                : `<span foreground="#555555">●</span>`);
    }

    private void setLed(int t, bool on)
    {
        hitLeds[t].setMarkup(on ? `<span foreground="#33CC33">●</span>`
                : `<span foreground="#333333">●</span>`);
    }

    private void updateBaseNoteLabel(int note)
    {
        static immutable names = ["C", "C#", "D", "D#", "E", "F", "F#", "G", "G#", "A", "A#", "B"];
        string nm(int n) { return names[n % 12] ~ (n / 12 - 2).to!string; }
        baseNoteLabel.setText(nm(note) ~ "–" ~ nm(note + TRACKS - 1));
    }

    /// Bringt alle Bedienelemente auf den Stand von `d` und Mixer/Instrumenten;
    /// setzt nur, was sich geändert hat, und löst dabei keine Rückmeldungen aus.
    private void syncFromModel(PatternData d)
    {
        syncing = true;
        scope (exit)
            syncing = false;
        if (cast(int) bpmSlider.getValue() != d.bpm)
            bpmSlider.setValue(d.bpm);
        foreach (t; 0 .. TRACKS)
        {
            if (instCombos[t].getActive() != d.instruments[t])
                instCombos[t].setActive(d.instruments[t]);
            if (muteButtons[t].getActive() != svc.isMuted(t))
                muteButtons[t].setActive(svc.isMuted(t));
            if (cast(int) volSliders[t].getValue() != svc.volume(t))
                volSliders[t].setValue(svc.volume(t));
            foreach (s; 0 .. STEPS)
                if (cellButtons[t][s].getActive() != d.cells[t][s])
                    cellButtons[t][s].setActive(d.cells[t][s]);
        }
        if (recBtn.getActive() != svc.isRecording())
            recBtn.setActive(svc.isRecording());
    }

    private void refreshList()
    {
        list.removeAll();
        knownNames = svc.listPatterns();
        foreach (n; knownNames)
        {
            auto l = new Label(n);
            l.setXalign(0);
            list.add(l);
        }
        list.showAll();
    }

    private void refreshMidiSources(int select = 0)
    {
        midiSources = svc.midiSources();
        midiCombo.removeAll();
        foreach (src; midiSources)
            midiCombo.appendText((src.connected ? "✔ " : "    ") ~ src.name);
        if (midiSources.length > 0)
            midiCombo.setActive(select < cast(int) midiSources.length ? select : 0);
    }

    private void updateMidiActivity()
    {
        foreach (t; 0 .. TRACKS)
            if (ledTicks[t] > 0 && --ledTicks[t] == 0)
                setLed(t, false);

        immutable count = svc.midiEventCount();
        if (count == lastMidiCount)
            return;
        immutable first = lastMidiCount < 0;
        lastMidiCount = count;
        if (count == 0)
            return;
        if (!first)
        {
            immutable t = svc.midiLastTrack();
            if (t >= 0 && t < TRACKS)
                flashLed(t);
        }
        midiInfo.setText(format(tr.midiEvents, count));
    }

    private void updatePlayhead()
    {
        int cur = svc.currentStep();
        if (cur != lastShown)
        {
            if (lastShown >= 0 && lastShown < STEPS)
                setHead(lastShown, false);
            if (cur >= 0 && cur < STEPS)
                setHead(cur, true);
            lastShown = cur;
        }
    }
}
