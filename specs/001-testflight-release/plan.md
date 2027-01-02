# Implementation Plan: Distribuzione di Turni con TestFlight

**Branch**: `001-testflight-release` (nome logico: il lavoro avviene su `main`) | **Date**: 2027-01-02 | **Spec**: [spec.md](./spec.md)

## Summary

Rendere Turni distribuibile a tester esterni: togliere la modifica del volume e il suono in background, affidando l'insistenza alla sveglia di sistema; avvisare prima della scadenza di 90 giorni; aggiungere manifesto privacy, informativa e assistenza; gestire l'archivio illeggibile; creare il percorso firmato di caricamento. Le scelte sono motivate in [research.md](./research.md).

## Technical Context

**Language/Version**: Swift 6.0, Xcode 27.3, SDK iOS 27.3

**Primary Dependencies**: SwiftUI, SwiftData, AlarmKit, AppIntents, AVFoundation, UserNotifications, BackgroundTasks. Nessuna libreria esterna. Si rimuove MediaPlayer.

**Storage**: SwiftData per turni e giorni; UserDefaults per preferenze e sveglie programmate. Nessuna migrazione.

**Testing**: Swift Testing (`TurniTests`) su iPhone 15 Pro simulato; prove delle sveglie su iPhone reale.

**Target Platform**: iPhone, iOS 26.0 o successivo

**Project Type**: mobile-app con progetto generato da XcodeGen

**Performance Goals**: nuovo squillo entro 30 secondi; sveglie entro 5 secondi dall'orario previsto

**Constraints**: nessun audio in background, nessuna modifica del volume, nessun server, nessun dato personale nel repository pubblico

**Scale/Scope**: 5 schede, 27 file Swift nell'app; fino a 10.000 tester esterni

## Constitution Check

*GATE: Must pass before Phase 0 research. Re-check after Phase 1 design.*

`.specify/memory/constitution.md` è ancora il modello vuoto: non esistono principi da verificare, quindi nessun gate è applicabile, né prima della ricerca né dopo la progettazione. Se viene compilata, questa sezione va rivista.

## Project Structure

### Documentation (this feature)

```text
specs/001-testflight-release/
├── spec.md
├── audit.md
├── plan.md
├── research.md
├── data-model.md
├── quickstart.md
├── contracts/
│   ├── alarm-behavior.md
│   ├── beta-expiry.md
│   ├── release-script.md
│   └── testflight-info.md
├── checklists/requirements.md
└── tasks.md                    # creato da /speckit-tasks
```

### Source Code (repository root)

```text
Config/
├── Info.plist                  # via "audio"; crittografia e data della beta
└── ExportOptions.plist         # nuovo, senza Team ID
Turni/
├── PrivacyInfo.xcprivacy       # nuovo
├── TurniApp.swift              # archivio illeggibile; rinnovo degli avvisi
├── Services/
│   ├── AppLinks.swift          # nuovo: indirizzi di privacy e assistenza
│   ├── BetaExpiry.swift        # nuovo: scadenza e notifiche
│   ├── Backup.swift            # voci Privacy e Assistenza nel menu
│   └── Alarm/
│       ├── Siren.swift         # solo in primo piano, senza VolumeKeeper
│       ├── AlarmIntents.swift  # stop senza riproduzione audio
│       ├── AlarmCenter.swift   # riprogrammazione; via ringBeforeExit
│       └── AlarmPlanner.swift  # tempi degli squilli e limite di un'ora
└── Views/
    ├── StorageErrorView.swift  # nuovo
    ├── Today/TodayView.swift   # avviso di scadenza
    └── Alarm/
        ├── AlarmView.swift     # spiegazione prima dell'attivazione
        └── ChallengeView.swift # suono solo ad app attiva
TurniTests/
├── AlarmTests.swift            # tempi e limite degli squilli
└── BetaExpiryTests.swift       # nuovo
docs/                           # nuovo: index, privacy, assistenza, guida tester
testflight/                     # nuovo: descrizione, novità, note per la revisione
scripts/
├── testflight.sh               # nuovo
└── pubblica.sh                 # versione letta da project.yml
project.yml                     # unica fonte di versione e build
```

**Structure Decision**: si mantiene la struttura attuale, con un solo target per l'app e uno per i test. Non serve un'estensione widget: le sveglie non usano il conto alla rovescia.

## Ordine di lavoro

1. **Sveglia** (US1): tempi puri e test, poi sirena, intent e testi.
2. **Conformità e stabilità** (US1): manifesto, Info.plist, archivio illeggibile.
3. **Scadenza** (US2): calcolo e test, avviso nell'app, notifiche.
4. **Privacy, assistenza e guida** (US3): pagine, GitHub Pages, collegamenti nell'app.
5. **Versione e caricamento**: `project.yml`, `pubblica.sh`, `testflight.sh`.
6. **Prove su iPhone reale**.
7. **TestFlight**: gruppo interno, poi revisione e link pubblico. Ogni passaggio esterno richiede conferma.

I punti da 1 a 5 si possono preparare senza l'iscrizione all'Apple Developer Program. Firma, caricamento e TestFlight la richiedono.

## Rischi

| Rischio | Risposta |
|---------|----------|
| Un tester ignora la scadenza e la sveglia non suona | Avviso nell'app, 3 notifiche, aggiornamenti automatici, nuova build ogni 60 giorni |
| Lo stop non avvia l'app se è stata chiusa dal selettore | Riserve ogni 30 secondi già programmate; prova obbligatoria su iPhone |
| Il revisore trova eccessiva l'insistenza | Opzione spenta all'inizio, spiegata prima, con limite di un'ora e note dedicate |
| Nome o identificativo non disponibili | Verifica in App Store Connect prima del primo caricamento |

## Decisioni del titolare

- Contatto pubblico: email dedicata (consigliata) o solo GitHub Issues.
- Attivazione di GitHub Pages sul repository pubblico.
- Numero massimo di tester del link (proposta: 50).

## Complexity Tracking

Nessuna violazione da giustificare.
