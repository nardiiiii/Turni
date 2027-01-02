# Verifica dei requisiti App Store

**Data**: 2027-01-02 · **Codice**: `adfbb59` (app 1.0.4)

Verifica sul codice, su una build Release non firmata e sul simulatore iPhone 15 Pro. Nessuna prova su iPhone reale, nessun accesso ad App Store Connect.

## Bloccanti

| # | Problema | Prova | Regola |
|---|----------|-------|--------|
| B1 | L'app rialza il volume al 70% mentre l'utente lo abbassa | `VolumeKeeper` in `Turni/Services/Alarm/Siren.swift` | 2.5.9: respinte le app che alterano i tasti del volume |
| B2 | Manca il manifesto privacy, ma l'app usa UserDefaults | Nessun `PrivacyInfo.xcprivacy` nel progetto o nella build | Motivazione obbligatoria; CA92.1 (codice da confermare) è quella per dati usati solo dall'app |
| B3 | Manca l'informativa privacy, nell'app e online | Nessun collegamento nel codice | 5.1.1(i) |
| B4 | Manca una pagina di assistenza con contatto | Il README non indica contatti | 1.5 |
| B5 | Manca il percorso di firma e invio | `scripts/pubblica.sh` produce solo un IPA non firmato | Necessario per il caricamento |
| B6 | Mancano immagini e testi della scheda | `screenshotURLs` vuoto in `turni.json` | 2.1, 2.3 |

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

## Da verificare dal titolare

- Iscrizione all'Apple Developer Program.
- Disponibilità del nome "Turni" e dell'identificativo `app.turni`.
- Stato di operatore commerciale (DSA).
- Prova della sveglia su iPhone reale.

## Scadenze e immagini

- Da aprile 2027: SDK 27 obbligatorio e immagini per iPhone Duo richieste alle app compilate con SDK 27.1 o successivo, quindi anche a Turni.
- Immagini iPhone: 1179×2556 è tra i formati accettati ed è quello del simulatore iPhone 15 Pro. Nessuna trasparenza.

## Fonti

- https://developer.apple.com/news/upcoming-requirements/
- https://developer.apple.com/app-store/submitting/
- https://developer.apple.com/app-store/review/guidelines/
- https://developer.apple.com/help/app-store-connect/reference/app-information/screenshot-specifications/
- https://developer.apple.com/help/app-store-connect/manage-compliance-information/manage-european-union-digital-services-act-trader-requirements/
