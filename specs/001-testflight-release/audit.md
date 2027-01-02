# Verifica dei requisiti per TestFlight

**Data**: 2027-01-02 · **Codice**: `adfbb59` (app 1.0.4)

Verifica sul codice, su una build Release non firmata e sul simulatore iPhone 15 Pro. Nessuna prova su iPhone reale, nessun accesso ad App Store Connect.

La beta per tester esterni deve rispettare le App Review Guidelines (2.2), quindi i problemi sotto valgono anche per TestFlight.

## Bloccanti

| # | Problema | Prova | Regola |
|---|----------|-------|--------|
| B1 | L'app rialza il volume al 70% mentre l'utente lo abbassa | `VolumeKeeper` in `Turni/Services/Alarm/Siren.swift` | 2.5.9: respinte le app che alterano i tasti del volume |
| B2 | Manca il manifesto privacy, ma l'app usa UserDefaults | Nessun `PrivacyInfo.xcprivacy` nel progetto o nella build | Motivazione obbligatoria; CA92.1, per dati usati solo dall'app |
| B3 | Manca l'informativa privacy, nell'app e online | Nessun collegamento nel codice | 5.1.1(i) |
| B4 | Manca una pagina di assistenza con contatto | Il README non indica contatti | 1.5 |
| B5 | Manca il percorso di firma e invio | `scripts/pubblica.sh` produce solo un IPA non firmato | Necessario per il caricamento |
| B6 | Mancano descrizione della beta e note per la revisione | Nessun testo nel progetto | Informazioni richieste per i tester esterni |
| B7 | Nessun avviso prima della scadenza di 90 giorni | Nessun controllo nel codice | Requisito del progetto: evita sveglie mancate |

## Rischi in revisione

| # | Rischio | Prova | Regola |
|---|---------|-------|--------|
| R1 | Suono continuo in background dopo lo stop | `Siren`, `RingAgainIntent`, modalità `audio` in `Config/Info.plist` | 2.5.4: servizi in background solo per lo scopo previsto |
| R2 | La sveglia riparte dopo la chiusura dell'app | `willTerminate` e `ringBeforeExit` | Può apparire ostile al revisore; va spiegata nelle note |
| R3 | Confusione con app sveglia o timer generiche | Categoria affollata | 4.3(b): serve un'esperienza diversa |

**Decisione (2027-01-02)**: R1 si risolve togliendo il suono in background; l'insistenza passa ai soli squilli della sveglia di sistema (FR-003). R2 resta e va spiegato nelle note per la revisione.

## Da sistemare

- **Chiusura improvvisa** se l'archivio dati non si apre: `fatalError` in `Turni/TurniApp.swift`.
- **Versione** ferma a 1.0 (1) in `project.yml`; quella vera arriva solo dallo script.
- **Crittografia**: dichiarazione assente in Info.plist. Nel codice non risulta crittografia propria.

## Già in regola

- Compilata con Xcode 27.3 e SDK iOS 27.3: soddisfa il minimo attuale (SDK 26) e quello di aprile 2027 (SDK 27).
- iOS minimo 26.0, sopra i minimi richiesti.
- Build Release riuscita; 19 test su 19 superati.
- Icona 1024×1024 senza trasparenza, anche in versione scura.
- Testo del permesso sveglie presente e chiaro.
- Nel codice Swift non risultano connessioni di rete, account, pubblicità o librerie esterne.
- I comandi di sviluppo (`-demo`, `-tab`) sono esclusi dalla build Release.
- Calcoli per spegnere la sveglia e relativo permesso notifiche sono facoltativi.

## Esito della US1 (2027-01-02, versione 1.1.0 build 6)

| Controllo | Esito |
|-----------|-------|
| Test automatici | 22 su 22 superati |
| Build Release | Riuscita, non firmata |
| Manifesto privacy nella build | Presente, `CA92.1` |
| `UIBackgroundModes` | Solo `fetch` |
| Dichiarazione sulla crittografia | Presente |
| Residui di volume, audio in background, `fatalError` | Nessuno |
| Archivio illeggibile | Schermata di errore, app aperta, file invariato; Riprova riapre i dati ripristinati |

Sveglia di prova sul simulatore iPhone 15 Pro (iOS 27.2), con tempi letti dai registri di sistema:

| Prova | Esito |
|-------|-------|
| Riserve senza interventi | Una ogni 30 s |
| Calcoli aperti per 40 s | Suona l'app, nessuno squillo di sistema |
| Uscita dai calcoli | Squillo dopo 11 s |
| Chiusura improvvisa dell'app | Squillo dopo 21 s |
| Calcoli risolti | Nessuno squillo per 75 s |

B1, B2 e R1 sono risolti. Il simulatore non prova: pulsante stop, blocco schermo, silenzioso, tasti volume e chiusura dal selettore. Restano da verificare su iPhone reale (T015).

### iPhone reale (riferito dal titolare, 2027-01-02)

| Prova | Esito |
|-------|-------|
| Bloccato e in silenzioso | Suona |
| Stop | Torna entro 30 s |
| Blocco durante i calcoli | Torna |
| Volume abbassato durante i calcoli | Resta basso; con il volume a zero subentra la sveglia di iOS |
| Calcoli risolti | Smette |
| Chiusura dal selettore, poi stop | Torna entrambe le volte |

T015 è chiusa con la conferma del titolare. Prima del caricamento (T039) restano le 10 ripetizioni di SC-003 e SC-004 e le prove non riferite: calcoli disattivati e notifiche negate.

## Esito della US2 (2027-01-02)

Test automatici: 27 su 27. Build Release riuscita. Prove sul simulatore iPhone 15 Pro (iOS 27.2), installando le versioni una sopra l'altra:

| Versione installata | Avviso in Oggi | Notifiche programmate |
|---------------------|----------------|-----------------------|
| Beta creata 80 giorni prima | "Questa versione scade il 12 gennaio" | 7 e 2 giorni prima; quella dei 14 era già passata |
| Aggiornamento creato oggi | Non previsto | 14, 7 e 2 giorni prima del 2 aprile; le precedenti sono sparite |
| Versione normale, senza data | Nessuno | Nessuna |

B7 è risolto. Non provati: arrivo effettivo delle notifiche nel giorno previsto, permesso negato e apertura di TestFlight (assente sul simulatore). Si verificano con il gruppo interno (T040).

## Da verificare dal titolare

- Iscrizione all'Apple Developer Program.
- Disponibilità del nome "Turni" e dell'identificativo `app.turni`.
- Se App Store Connect chiede la dichiarazione DSA anche per TestFlight.
- Prova della sveglia su iPhone reale.

## Scadenze

- Ogni build TestFlight scade dopo 90 giorni.
- Da aprile 2027 i caricamenti richiedono l'SDK 27: già soddisfatto.
- Immagini e scheda App Store non servono per TestFlight.

## Fonti

- https://developer.apple.com/news/upcoming-requirements/
- https://developer.apple.com/app-store/submitting/
- https://developer.apple.com/app-store/review/guidelines/
- https://developer.apple.com/testflight/
- https://developer.apple.com/help/app-store-connect/test-a-beta-version/testflight-overview/
- https://developer.apple.com/help/app-store-connect/test-a-beta-version/provide-test-information/
- https://developer.apple.com/help/app-store-connect/test-a-beta-version/invite-external-testers/
