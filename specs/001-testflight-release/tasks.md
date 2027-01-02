---

description: "Attività per distribuire Turni con TestFlight"
---

# Tasks: Distribuzione di Turni con TestFlight

**Input**: [Design documents](./)

**Prerequisites**: plan.md, spec.md, research.md, data-model.md, contracts/

**Tests**: inclusi dove previsti da plan.md e quickstart.md: tempi degli squilli e scadenza della beta. Il resto si verifica con quickstart.md.

**Organization**: attività raggruppate per storia utente.

## Format: `[ID] [P?] [Story] Description`

- **[P]**: eseguibile in parallelo (file diversi, nessuna dipendenza aperta)
- **[Story]**: storia di riferimento in spec.md
- **CONFERMA**: azione esterna, da eseguire solo dopo il sì esplicito del titolare
- **TITOLARE**: passaggio che richiede il titolare, il suo account o il suo iPhone

---

## Phase 1: Setup

**Purpose**: una sola fonte per versione e build

- [X] T001 Impostare versione 1.1.0 e build 6 in `project.yml`, secondo data-model.md `Versione.MARKETING_VERSION` e data-model.md `Versione.CURRENT_PROJECT_VERSION`; rigenerare con `xcodegen` e verificare che i 19 test attuali passino

---

## Phase 2: Foundational

**Purpose**: indirizzi pubblici usati da più storie

- [X] T002 Creare `Turni/Services/AppLinks.swift` con gli indirizzi di privacy e assistenza di contracts/testflight-info.md e quello per aprire TestFlight

**Checkpoint**: le storie possono iniziare

---

## Phase 3: User Story 1 - L'app rispetta le regole per la beta pubblica (Priority: P1) 🎯 MVP

**Goal**: nessuna violazione nota e sveglia ancora insistente

**Independent Test**: controlli statici e prove della sveglia di quickstart.md, sezioni 1, 2, 3 e 5

### Tests for User Story 1

- [X] T003 [US1] Aggiungere in `TurniTests/AlarmTests.swift` test, inizialmente falliti, su intervallo di 30 secondi, 8 riserve, primo squillo dopo 15 o 10 secondi e nessuno squillo oltre il limite di data-model.md `Wake.ringIDs`, anche dopo un posticipo

### Implementation for User Story 1

- [X] T004 [US1] Aggiornare `Turni/Services/Alarm/AlarmPlanner.swift` con i tempi di contracts/alarm-behavior.md e con un limite in `ringDates` calcolato da data-model.md `Wake.fireDate`
- [X] T005 [US1] In `Turni/Services/Alarm/AlarmCenter.swift` applicare il limite a programmazione, posticipo e `ringAgain`; eliminare `ringBeforeExit` e mantenere l'ordine "prima i nuovi squilli, poi annulla i vecchi" di data-model.md `Wake.ringIDs`
- [X] T006 [US1] In `Turni/Services/Alarm/Siren.swift` eliminare `VolumeKeeper`, MediaPlayer e `willTerminate`; suonare solo ad app attiva; rinnovare lo squillo di guardia solo se il suono è udibile; all'uscita fermare il suono e riprogrammare dopo 10 secondi dentro `BackgroundWork`
- [X] T007 [US1] In `Turni/Services/Alarm/AlarmIntents.swift` togliere `AudioPlaybackIntent` e l'avvio della sirena da `RingAgainIntent`; riprogrammare dopo 15 secondi, inviare una sola notifica e tentare ancora l'apertura dei calcoli
- [X] T008 [P] [US1] In `Turni/Views/Alarm/ChallengeView.swift` avviare il suono solo con l'app attiva
- [X] T009 [P] [US1] In `Turni/Views/Alarm/AlarmView.swift` mostrare il testo di contracts/alarm-behavior.md anche con i calcoli spenti
- [X] T010 [US1] In `Config/Info.plist` togliere `audio` da `UIBackgroundModes`, mantenendo `fetch`, e aggiungere `ITSAppUsesNonExemptEncryption` falso
- [X] T011 [P] [US1] Creare `Turni/PrivacyInfo.xcprivacy` come deciso in research.md, sezione 3
- [X] T012 [P] [US1] Creare `Turni/Views/StorageErrorView.swift` con spiegazione, Riprova e Assistenza, usando `Turni/Services/AppLinks.swift`
- [X] T013 [US1] In `Turni/TurniApp.swift` sostituire `fatalError` con `StorageErrorView` e permettere un nuovo tentativo senza modificare i file dei dati
- [X] T014 [US1] Eseguire quickstart.md sezioni 1, 2 e 5; controllare nella build Release che il manifesto sia incluso e `audio` assente; annotare l'esito in `specs/001-testflight-release/audit.md`
- [X] T015 [US1] TITOLARE: provare la sveglia su iPhone reale con quickstart.md sezione 3, compreso lo stop dopo la chiusura dal selettore; annotare l'esito in `specs/001-testflight-release/audit.md`

**Checkpoint**: l'app è conforme e la sveglia affidabile

---

## Phase 4: User Story 2 - Il tester non resta senza sveglia per la scadenza (Priority: P1)

**Goal**: avviso in tempo e istruzioni per aggiornare

**Independent Test**: quickstart.md sezione 6, con date di creazione simulate

### Tests for User Story 2

- [X] T016 [P] [US2] Creare `TurniTests/BetaExpiryTests.swift` con test, inizialmente falliti, per 15, 14, 7, 2 e 0 giorni, data assente, data non valida e avvisi già passati

### Implementation for User Story 2

- [X] T017 [US2] Aggiungere in `Config/Info.plist` la data della beta, letta da un'impostazione di build vuota per default in `project.yml`
- [X] T018 [US2] Creare `Turni/Services/BetaExpiry.swift` con il calcolo di data-model.md `Scadenza della beta.Data di creazione`, data-model.md `Scadenza della beta.Scadenza` e data-model.md `Scadenza della beta.Avvisi`
- [X] T019 [US2] Aggiungere in `Turni/Services/BetaExpiry.swift` le notifiche alle 18:00 con il testo di contracts/beta-expiry.md, sostituendo quelle della versione precedente
- [X] T020 [US2] In `Turni/TurniApp.swift` riprogrammare gli avvisi all'avvio e nel rinnovo in background, anche con la sveglia automatica spenta
- [X] T021 [P] [US2] In `Turni/Views/Today/TodayView.swift` mostrare da 14 giorni prima data, istruzioni e pulsante per TestFlight; con notifiche negate, invitare a consentirle
- [X] T022 [P] [US2] In `Turni/Views/Alarm/AlarmView.swift` chiedere nella beta il permesso notifiche quando si attiva la sveglia, spiegandone il motivo e senza bloccare nulla se negato
- [X] T023 [US2] Eseguire quickstart.md sezione 6 sul simulatore iPhone 15 Pro e annotare l'esito in `specs/001-testflight-release/audit.md`

**Checkpoint**: nessuna scadenza silenziosa

---

## Phase 5: User Story 3 - Il tester installa e sa a chi rivolgersi (Priority: P2)

**Goal**: installazione semplice, informativa chiara e contatto

**Independent Test**: una persona esterna segue solo la guida; quickstart.md sezioni 4 e 7

### Implementation for User Story 3

- [X] T024 [US3] TITOLARE: scegliere il contatto pubblico e il limite del link; registrare le scelte in `specs/001-testflight-release/contracts/testflight-info.md`
- [X] T025 [P] [US3] Creare `docs/privacy.html` con i contenuti di contracts/testflight-info.md e il contatto approvato in T024
- [X] T026 [P] [US3] Creare `docs/assistenza.html` con il contatto approvato in T024 e le risposte su permessi, aggiornamento e versione scaduta
- [X] T027 [P] [US3] Creare `docs/guida.html` con i 7 punti della guida in contracts/testflight-info.md
- [X] T028 [US3] Creare `docs/index.html` con presentazione e collegamenti alle tre pagine
- [X] T029 [P] [US3] Aggiungere Privacy e Assistenza al menu in `Turni/Services/Backup.swift`, aggiornando l'etichetta di accessibilità del menu
- [X] T030 [P] [US3] Scrivere `testflight/descrizione.md`, `testflight/novita.md` e `testflight/note-revisione.md` secondo contracts/testflight-info.md, senza contatti personali
- [ ] T031 [US3] CONFERMA: fare il push e attivare GitHub Pages dalla cartella `docs/`; verificare le pagine senza accesso
- [ ] T032 [US3] Eseguire quickstart.md sezione 4 e annotare l'esito in `specs/001-testflight-release/audit.md`

**Checkpoint**: tutto il materiale per i tester è pronto

---

## Phase 6: Distribuzione e rifinitura

- [ ] T033 Modificare `scripts/pubblica.sh` perché legga la versione da `project.yml`, secondo contracts/release-script.md, senza data della beta
- [ ] T034 [P] Creare `Config/ExportOptions.plist` per `app-store-connect`, con gestione automatica della build disattivata e senza Team ID
- [ ] T035 Creare `scripts/testflight.sh` con `prepara` e `carica` e tutti i controlli di contracts/release-script.md
- [ ] T036 [P] Aggiornare `README.md` con TestFlight, privacy, assistenza e nuova procedura di versione
- [ ] T037 Eseguire `scripts/pubblica.sh prepara` senza pubblicare e controllare `turni.json`, IPA e assenza di avvisi di scadenza (quickstart.md sezione 8)
- [ ] T038 TITOLARE: verificare iscrizione all'Apple Developer Program, nome e identificativo; creare l'app in App Store Connect; se l'identificativo cambia, aggiornare `project.yml`, `Config/Info.plist`, `Turni/TurniApp.swift` e `scripts/deploy.sh`
- [ ] T039 Eseguire `scripts/testflight.sh prepara` e correggere ogni errore o avviso (richiede T015, T038 e le ripetizioni di SC-003 e SC-004)
- [ ] T040 CONFERMA: eseguire `scripts/testflight.sh carica` e provare la build con il gruppo interno
- [ ] T041 CONFERMA: inserire in App Store Connect i testi di `testflight/`, richiedere la revisione e attivare il link con il limite scelto
- [ ] T042 TITOLARE: far seguire la guida ad almeno 3 tester esterni e registrare esito e data della build successiva in `specs/001-testflight-release/audit.md`

---

## Dependencies & Execution Order

### Phase Dependencies

- **Phase 1 → Phase 2 → storie**
- **US1**: dipende dalla Phase 2
- **US2**: dipende dalla Phase 2; dopo US1 per i file comuni `Info.plist`, `TurniApp.swift` e `AlarmView.swift`
- **US3**: dipende dalla Phase 2; indipendente da US1 e US2
- **Phase 6**: T033–T036 possono iniziare dopo la Phase 1; T035 richiede T010, T011, T017 e T034; T039 richiede tutte le storie

### Within Each User Story

- US1: T003 → T004 → T005 → T006 → T007; T012 → T013; poi T014 → T015
- US2: T016 e T017 → T018 → T019 → T020; T021 e T022 dopo T019; poi T023
- US3: T024 → T025, T026 → T028 → T031 → T032
- Distribuzione: T033 → T037; T038 → T039 → T040 → T041 → T042

### Parallel Opportunities

- US1: T008, T009, T011 e T012
- US2: T016 insieme a T017; T021 insieme a T022
- US3: T025, T026, T027, T029 e T030
- Distribuzione: T034 e T036

---

## Parallel Example: User Story 1

```text
Task: "T009 testo sui calcoli in Turni/Views/Alarm/AlarmView.swift"
Task: "T011 manifesto in Turni/PrivacyInfo.xcprivacy"
Task: "T012 schermata di errore in Turni/Views/StorageErrorView.swift"
```

## Parallel Example: User Story 2

```text
Task: "T016 test in TurniTests/BetaExpiryTests.swift"
Task: "T017 data della beta in Config/Info.plist e project.yml"
```

## Parallel Example: User Story 3

```text
Task: "T027 guida in docs/guida.html"
Task: "T029 voci del menu in Turni/Services/Backup.swift"
Task: "T030 testi in testflight/"
```

---

## Implementation Strategy

### MVP First

1. Phase 1 e Phase 2.
2. US1, poi **fermarsi e provare la sveglia su iPhone reale** (T015).
3. L'MVP è utile al titolare, ma **non va dato ad altri senza US2**: la scadenza sarebbe silenziosa.

### Incremental Delivery

1. US1: app conforme.
2. US2: scadenza sicura; possibile la prova con il gruppo interno, completando T033–T040.
3. US3: materiale per i tester; poi revisione e link pubblico.

---

## Notes

- Ogni push richiede la conferma del titolare.
- Le attività TITOLARE e CONFERMA non si segnano come completate senza il suo riscontro.
- Nessun dato personale nei file: il repository è pubblico.
