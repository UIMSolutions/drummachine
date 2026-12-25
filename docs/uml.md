# UML

## Komponenten
Durchgezogen: verwendet. Gestrichelt: wird umgesetzt von.
```mermaid
flowchart LR
  Window[presentation.webview] --> HTTP
  Browser --> HTTP[presentation.http]
  HTTP --> Web["presentation.web<br/>Pages, LiveSocket"]
  HTTP --> Rest[presentation.rest]
  CLI[presentation.cli] --> T([ITranslator])
  Web --> T
  Web --> M([IDrumMachine])
  Rest --> M
  M -.-> UC[ControlDrumMachine]
  T -.-> TS[TranslationService]
  UC --> D["domain<br/>Pattern, Mixer, Sequencer"]
  UC --> A([IAudioOutput]) -.-> SDL[SdlAudioOutput]
  UC --> MI([IMidiInput]) -.-> ALSA[AlsaMidiInput]
  UC --> P([IPatternRepository]) -.-> FP["FilePatternRepository<br/>MemoryPatternRepository"]
  UC --> S([ISettingsRepository]) -.-> FS[FileSettingsRepository]
  UC --> W([IWavStorage]) -.-> FW[FileWavStorage]
  TS --> TR([ITranslationRepository]) -.-> ET["EmbeddedTranslationRepository<br/>FileTranslationRepository"]
```

## Domäne
```mermaid
classDiagram
  Sequencer --> Pattern
  Sequencer --> Mixer
  Sequencer *-- "8" Voice
  StoredPattern *-- PatternData
  class Pattern { isSet() set() instrument() setInstrument() clear() }
  class Mixer { volume() setVolume() isMuted() setMuted() gain() }
  class Sequencer { play() stop() setBpm() setRecording() trigger() render() }
  class PatternData { bpm instruments cells }
```

## Feld umschalten
```mermaid
sequenceDiagram
  participant B as Browser / Fenster
  participant L as LiveSocket
  participant U as ControlDrumMachine
  participant P as Pattern
  participant A as Audio-Thread
  B->>L: {"t":"step","track":0,"step":4,"on":true}
  L->>U: setStep(0, 4, true)
  U->>P: set (atomar)
  A->>P: isSet (atomar)
  L-->>B: {"t":"state",...} an alle Verbindungen
```
