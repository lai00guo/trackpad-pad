# Trackpad Pad: istruzioni per costruire l'app

App per macOS, uso personale. Mentre tieni premuto il **⌘ destro**, i bordi del trackpad diventano tre cursori. Quando lo rilasci, il trackpad torna normale.

## 0. Prima di iniziare: cosa si può fare su un server cloud

Un server Linux **non può compilare né provare questa app**: servono macOS, i suoi framework e un trackpad vero. Il lavoro va quindi diviso così:

| Dove | Cosa |
|---|---|
| Server cloud (Linux, Swift 5.9 o successivo) | Scrivere tutto il codice; compilare e testare solo `PadCore`, la logica pura |
| Mac | Compilare l'app, concedere i permessi, provare tutto ciò che tocca trackpad, volume, luminosità e video |

Non dichiarare funzionante nulla della parte Mac finché non è stato provato sul Mac.

## 1. Cosa deve fare

```
┌───────────────────────────┐
│ ☀                       🔊 │
│ su/giù    normale    su/giù│
│ ☀                       🔊 │
│      ◀◀  ── video ──  ▶▶   │
└───────────────────────────┘
```

- **Bordo destro, su/giù:** volume.
- **Bordo sinistro, su/giù:** luminosità dello schermo integrato.
- **Bordo basso, destra/sinistra:** avanti e indietro nel video.
- **Centro e gesti a due o più dita:** comportamento normale di macOS.
- I cursori sono **relativi**: partono dal valore attuale, senza salti quando appoggi il dito.
- Mentre usi un cursore il puntatore resta fermo e i clic non passano.
- Piccolo indicatore a schermo: percentuale per volume e luminosità, `12:40 / 38:00` per il video.
- Leggero scatto aptico a ogni passo.
- App solo nella barra dei menu (niente icona nel Dock), con due voci: attiva/disattiva ed esci.

**Fuori dal progetto:** pulsanti, disegno di forme, layout per app, schermata impostazioni, licenze, aggiornamenti automatici, sblocco con il viso.

**Originalità:** il comportamento si ispira a ZincWolf Trackpad, ma il codice va scritto da zero. Non decompilare la loro app e non copiarne codice, grafica, testi, nome o icona.

## 2. Cosa è già stato provato

Mac con Apple Silicon, macOS 27.3, Swift 6.1.2, solo Command Line Tools (senza Xcode).

| Prova | Esito |
|---|---|
| Leggere le dita con `MultitouchSupport` | **Funziona.** 600 frame in 20 s, fino a 3 dita, coordinate tra 0 e 1 |
| Leggere e cambiare la luminosità con `DisplayServices` | **Funziona.** 1.0 → 0.85 → 1.0 |
| Leggere la posizione del video con `MediaRemote` da un eseguibile Swift | **Non funziona.** Risposta vuota |
| Leggere la posizione del video con `MediaRemote` tramite `osascript` | **Funziona.** Durata e posizione corrette nel formato |
| **Spostare** il video | **Da provare** |
| Bloccare il puntatore, volume, scatto aptico, indicatore | **Da provare** |

`MultitouchSupport`, `DisplayServices` e `MediaRemote` sono framework privati di Apple: un aggiornamento di macOS può romperli. Caricarli con `dlopen`/`dlsym`; se un simbolo manca, disattivare solo quel cursore e non far chiudere l'app.

## 3. Struttura

Swift Package con `swift-tools-version: 5.9`. Il target `TrackpadPad` va dichiarato solo su macOS (`#if os(macOS)` in `Package.swift`), così su Linux il pacchetto compila.

```
Package.swift
Sources/PadCore/          logica pura, senza import di framework Apple
  Zones.swift             da coordinate a zona
  PadSession.swift        macchina a stati: inattivo → armato → cursore attivo
  SliderMath.swift        spostamento del dito → variazione del valore
Sources/TrackpadPad/      solo macOS
  main.swift              avvio, icona nella barra dei menu
  TouchReader.swift       MultitouchSupport
  KeyAndPointer.swift     tasto ⌘ destro, blocco del puntatore
  Volume.swift            CoreAudio
  Brightness.swift        DisplayServices
  VideoSeek.swift         posizione reale, con le frecce come riserva
  HUD.swift               indicatore a schermo
Tests/PadCoreTests/
scripts/make-app.sh       crea e firma TrackpadPad.app
```

## 4. Logica (`PadCore`)

Coordinate normalizzate, con `x` da sinistra a destra. Si presume che `y` cresca dal basso verso l'alto: **verificarlo sul Mac**.

Valori iniziali, da tenere come costanti in un solo punto e tarare a mano:

| Costante | Valore |
|---|---|
| Fascia sinistra | `x < 0.12` |
| Fascia destra | `x > 0.88` |
| Fascia bassa | `y < 0.15` |
| Movimento minimo per attivare un cursore | `0.02` |
| Volume e luminosità | tutta l'altezza = 100% |
| Video | tutta la larghezza = 120 secondi |

Regole:

1. La zona si decide **quando il dito si appoggia** e non cambia fino a quando si alza.
2. Negli angoli bassi decide la prima direzione: orizzontale = video, verticale = volume o luminosità.
3. Se il dito parte dal centro, l'app non fa nulla finché non viene alzato.
4. Se arriva un secondo dito, il cursore si annulla e non riparte finché tutte le dita non sono alzate.
5. Se con il ⌘ destro premuto si preme un altro tasto (per esempio ⌘C), l'app resta inattiva fino al rilascio del ⌘.
6. Al rilascio del ⌘ tutto torna normale subito, anche con il dito ancora appoggiato.
7. I valori restano tra 0 e 1; il video resta tra 0 e la durata.

Scrivere un test per ognuna di queste regole. Girano sul server con `swift test`.

## 5. Parte macOS

### Dita

Codice provato (legge solo il primo dito):

```swift
typealias FrameCallback = @convention(c) (UnsafeMutableRawPointer?, UnsafeMutableRawPointer?, Int32, Double, Int32) -> Int32

let h = dlopen("/System/Library/PrivateFrameworks/MultitouchSupport.framework/MultitouchSupport", RTLD_NOW)
// MTDeviceCreateDefault:           () -> UnsafeMutableRawPointer?
// MTRegisterContactFrameCallback:  (UnsafeMutableRawPointer, FrameCallback) -> Void
// MTDeviceStart:                   (UnsafeMutableRawPointer, Int32) -> Int32     secondo argomento 0; ritorna 0 se ok
// MTDeviceStop:                    (UnsafeMutableRawPointer) -> Int32

// Nel callback: (device, dati, numeroDita, timestamp, frame)
let x = data.load(fromByteOffset: 32, as: Float.self)
let y = data.load(fromByteOffset: 36, as: Float.self)
```

- Il numero di dita è il terzo argomento e basta per le regole 3 e 4. Non leggere i dati delle altre dita: la dimensione di ogni elemento non è stata verificata.
- Il callback può arrivare su un altro thread: passare i dati al thread principale.
- Ricreare il dispositivo dopo lo stop del Mac (`NSWorkspace.didWakeNotification`).

### Tasto e puntatore

- `CGEvent.tapCreate` attivo, su `flagsChanged`, `keyDown`, movimenti e clic del mouse.
- ⌘ destro = codice tasto `54` (il sinistro è `55`). Reagire solo al destro.
- Con un cursore attivo, scartare movimenti e clic. Se il puntatore si muove comunque, provare `CGAssociateMouseAndMouseCursorPosition(0)`, da riportare **sempre** a `1` al rilascio, all'uscita e in caso di errore.
- Se macOS disattiva il tap (`tapDisabledByTimeout`), riattivarlo.

### Luminosità

Provato:

```swift
// /System/Library/PrivateFrameworks/DisplayServices.framework/DisplayServices
// DisplayServicesGetBrightness: (UInt32, UnsafeMutablePointer<Float>) -> Int32
// DisplayServicesSetBrightness: (UInt32, Float) -> Int32
// Valori 0...1, ritorna 0 se ok
```

Usare lo schermo integrato (`CGDisplayIsBuiltin`), non quello principale. I monitor esterni sono fuori dal progetto.

### Volume

CoreAudio, dispositivo di uscita predefinito, proprietà `kAudioHardwareServiceDeviceProperty_VirtualMainVolume`. Se l'uscita non permette di regolare il volume (capita con HDMI), mostrarlo nell'indicatore e non fare altro. Alzando il volume, togliere il muto.

### Video

**Prima scelta: posizione reale.** L'accesso diretto dall'app non risponde, quindi passare da `osascript`. Lettura provata:

```javascript
// osascript -l JavaScript nowplaying.js
ObjC.import('Foundation');
$.NSBundle.bundleWithPath('/System/Library/PrivateFrameworks/MediaRemote.framework/').load;
function run() {
  const R = $.NSClassFromString('MRNowPlayingRequest');
  const item = R.localNowPlayingItem;
  if (!item || item.isNil()) return 'none';
  const info = item.nowPlayingInfo;
  const get = k => { const v = info.valueForKey(k); return v.isNil() ? 'none' : String(ObjC.unwrap(v.description)); };
  return [get('kMRMediaRemoteNowPlayingInfoDuration'),
          get('kMRMediaRemoteNowPlayingInfoElapsedTime'),
          get('kMRMediaRemoteNowPlayingInfoPlaybackRate')].join(' ');
}
```

- Per spostare il video, provare `MRMediaRemoteSetElapsedTime(Double)`: il simbolo esiste, ma non è mai stato chiamato. Provarlo prima dall'app e poi da `osascript`.
- La posizione letta può essere vecchia se il video è in riproduzione: confrontarla con il campo `kMRMediaRemoteNowPlayingInfoTimestamp`, se presente.
- Leggere la posizione quando il dito si appoggia. Aggiornare l'indicatore di continuo, ma inviare lo spostamento al massimo circa 5 volte al secondo e una volta finale quando il dito si alza.

**Riserva: frecce.** Se la posizione non è disponibile o lo spostamento non ha effetto, inviare ← (codice `123`) o → (codice `124`) a ogni `0.05` di corsa. **Azzerare i modificatori dell'evento** (`event.flags = []`): il ⌘ è premuto, e ⌘← nel browser fa tornare alla pagina precedente. In questo caso il video deve essere in primo piano. Gli eventi generati dall'app vanno marcati (`eventSourceUserData`), altrimenti fanno scattare la regola 5.

### Indicatore e scatto

- `NSPanel` senza bordi, non attivabile, trasparente ai clic, in basso al centro, visibile anche a schermo intero. Non deve mai togliere il focus al video.
- `NSHapticFeedbackManager.defaultPerformer`, uno scatto ogni 5%. Se non si sente con l'app in secondo piano, lasciarlo fuori.

## 6. Permessi e firma

- Serve il permesso per controllare il Mac. Si chiama **Accessibilità** fino a macOS 26 e, secondo la guida di ZincWolf, **System & App Protection Override** da macOS 27.3 (Impostazioni di Sistema → Privacy e sicurezza). Lì l'app si aggiunge con `+` e poi si sceglie "Override System Protections".
- È un permesso molto ampio. **Se il Mac è aziendale, chiedere prima all'IT.**
- Nessun permesso per webcam, microfono o rete. L'app non salva e non invia nulla.
- `Info.plist` con `LSUIElement = true`.
- Per l'uso locale basta la firma ad hoc (`codesign -s -`), ma a ogni ricompilazione macOS può richiedere di nuovo il permesso. Un certificato locale autofirmato evita il problema.

## 7. Ordine di lavoro

| Passo | Dove | Fatto quando |
|---|---|---|
| 1. `PadCore` e test | Server | `swift test` passa, con un test per ogni regola della sezione 4 |
| 2. Codice macOS e `make-app.sh` | Server | Scritto; la compilazione si verifica al passo 3 |
| 3. Compilazione | Mac | L'app parte e compare nella barra dei menu |
| 4. Prova dello spostamento video | Mac | Si sa se funziona la posizione reale o servono le frecce |
| 5. Volume e luminosità | Mac | Seguono il dito, senza salti |
| 6. Video | Mac | Funziona su YouTube in Safari e Chrome |
| 7. Taratura delle fasce | Mac | Nessuna attivazione per sbaglio in 10 minuti di uso normale |

## 8. Controllo finale sul Mac

- [ ] Senza ⌘ destro il trackpad si comporta esattamente come prima.
- [ ] ⌘C, ⌘V e ⌘Tab funzionano con entrambi i tasti ⌘.
- [ ] Scorrimento a due dita e pinch funzionano anche con ⌘ destro premuto.
- [ ] Il puntatore torna libero dopo ogni rilascio, anche chiudendo l'app a metà gesto.
- [ ] Con nessun video aperto, il bordo basso non fa danni.
- [ ] Dopo stop e riattivazione del Mac, i cursori funzionano ancora.
- [ ] Con la riserva a frecce, il browser non cambia mai pagina.
