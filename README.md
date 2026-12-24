# Trackpad Pad

Tieni premuto il **⌘ destro** e i bordi del trackpad del Mac diventano tre cursori. Lo rilasci e il trackpad torna normale.

```
┌───────────────────────────┐
│ ☀                       🔊 │
│ su/giù    normale    su/giù│
│ ☀                       🔊 │
│      ◀◀  ── video ──  ▶▶   │
└───────────────────────────┘
```

- **Bordo destro, su e giù:** volume
- **Bordo sinistro, su e giù:** luminosità dello schermo del Mac
- **Bordo basso, a destra e a sinistra:** avanti e indietro nel video

Si usa con un dito solo. Prima premi ⌘, poi appoggi il dito.

## Prima di installarla

**È una prima versione, fatta per uso personale.** La logica dei gesti ha i suoi test, ma l'uso vero è ancora in prova: qualcosa può non funzionare.

**Chiede un permesso molto ampio.** Le serve per sentire il ⌘ destro e fermare il puntatore mentre usi un cursore. macOS però non dà permessi più piccoli per farlo: ti avviserà che l'app può leggere tutto quello che scrivi e controllare tutto il Mac. L'app non salva nulla e non usa la rete. Il codice è tutto qui, quindi puoi controllare prima di fidarti. Se il Mac è dell'azienda, chiedi prima all'IT.

**Può smettere di funzionare con un aggiornamento di macOS**, perché usa parti del sistema che Apple non documenta.

L'ho compilata solo su un Mac con Apple Silicon e macOS 27.3. Su altre versioni non è provata.

## Installazione

Non c'è un'app già pronta da scaricare: si compila sul proprio Mac, dal Terminale.

1. Installa gli strumenti di Apple, se non li hai già:

   ```
   xcode-select --install
   ```

2. Scarica e compila (ci vuole un minuto o due):

   ```
   git clone https://github.com/lai00guo/trackpad-pad.git
   cd trackpad-pad
   scripts/make-app.sh
   open TrackpadPad.app
   ```

3. Dai il permesso in **Impostazioni di Sistema → Privacy e sicurezza → Ignora protezioni di sistema e app** (fino a macOS 26 si chiama **Accessibilità**). Se l'app non è nell'elenco, aggiungila con `+`.

4. Clicca l'icona con i cursori nella barra dei menu e scegli **Attivo**. Se compare "Manca il permesso", esci dall'app e riaprila.

Se la ricompili, macOS può chiederti di nuovo il permesso.

## Spegnerla o toglierla

Dall'icona nella barra dei menu puoi disattivarla o uscire. Per toglierla del tutto, elimina la cartella e rimuovi l'app dalla stessa pagina dei permessi.

## Per chi vuole metterci le mani

- `Sources/PadCore`: la logica dei gesti. I valori da regolare, come la larghezza dei bordi, sono in `Zones.swift`.
- `Sources/TrackpadPad`: la parte che parla con macOS.
- `swift test` fa girare i test.
- [ISTRUZIONI.md](ISTRUZIONI.md) è il documento di progetto da cui è nata l'app.

L'idea viene da ZincWolf Trackpad. Il codice è scritto da zero.
