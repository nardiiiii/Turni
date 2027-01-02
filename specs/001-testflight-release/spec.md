# Feature Specification: Distribuzione di Turni con TestFlight

**Feature Branch**: `001-testflight-release`

**Created**: 2027-01-02 · **Updated**: 2027-01-02

**Status**: Draft

**Input**: User description: "vorrei pubblicare l'app su app store, verificare se è tutto in regola [...] e vedi se bisogna sistemare qualcosa". Modificata dal titolare lo stesso giorno: distribuire l'app ad altri con TestFlight; la pubblicazione su App Store esce dall'ambito.

Le prove raccolte sull'app attuale sono in [audit.md](audit.md).

## User Scenarios & Testing *(mandatory)*

### User Story 1 - L'app rispetta le regole per la beta pubblica (Priority: P1)

Il titolare vuole caricare una versione priva di violazioni note, senza perdere la funzione principale: svegliarsi in base al turno.

**Why this priority**: anche le beta per tester esterni passano dalla revisione di Apple; senza queste correzioni possono essere respinte.

**Independent Test**: ripetere i controlli di audit.md sulla versione candidata e provare la sveglia su un iPhone reale.

**Acceptance Scenarios**:

1. **Given** una sveglia con calcoli che sta suonando, **When** l'utente abbassa il volume con i tasti, **Then** l'app non lo rialza.
2. **Given** la versione candidata, **When** viene caricata, **Then** supera i controlli automatici senza segnalazioni sulla privacy.
3. **Given** il permesso sveglie o notifiche negato, **When** l'utente usa calendario, riepilogo e backup, **Then** tutto funziona e l'app spiega cosa manca alla sveglia.
4. **Given** una sveglia con calcoli, **When** l'utente preme stop, blocca il telefono o chiude l'app, **Then** l'app non emette suoni in background e la sveglia di sistema torna a suonare entro 30 secondi.
5. **Given** una sveglia con calcoli che sta suonando, **When** l'utente risolve tutti i calcoli, **Then** la sveglia si spegne e non suona più per quel turno.
6. **Given** i calcoli disattivati, **When** l'utente apre le impostazioni della sveglia, **Then** legge che la sveglia tornerà a suonare finché non li risolve, prima di attivarli.

---

### User Story 2 - Il tester non resta senza sveglia per la scadenza (Priority: P1)

Chi usa la beta viene avvisato in tempo che la sua versione sta per scadere e sa come aggiornarla.

**Why this priority**: una versione scaduta non si apre più. Chi si affida a Turni per andare al lavoro potrebbe accorgersene quando la sveglia non suona.

**Independent Test**: simulare una versione vicina alla scadenza e controllare avvisi e notifiche.

**Acceptance Scenarios**:

1. **Given** una beta a 14 giorni o meno dalla scadenza, **When** l'utente apre l'app, **Then** vede la data e le istruzioni per aggiornare.
2. **Given** le notifiche consentite, **When** mancano 14, 7 e 2 giorni, **Then** arriva una notifica anche se l'app non viene aperta.
3. **Given** un aggiornamento installato e aperto, **When** passa la vecchia scadenza, **Then** non arrivano gli avvisi della versione precedente.
4. **Given** una versione non distribuita con TestFlight, **When** l'utente la usa, **Then** non vede alcun avviso di scadenza.

---

### User Story 3 - Il tester installa e sa a chi rivolgersi (Priority: P2)

Chi riceve il link installa Turni senza pagare, legge come sono trattati i suoi dati e trova un contatto.

**Why this priority**: serve per dare l'app ad altri in modo semplice e trasparente.

**Independent Test**: una persona esterna segue soltanto le istruzioni, dal link alla prima sveglia.

**Acceptance Scenarios**:

1. **Given** il link di invito, **When** una persona segue le istruzioni, **Then** installa l'app e fa suonare una sveglia di prova.
2. **Given** l'app aperta, **When** cerca privacy o assistenza, **Then** le raggiunge in non più di 3 tocchi e senza alcun account.
3. **Given** una precedente installazione tramite SideInstaller, **When** il tester segue le istruzioni, **Then** trasferisce i dati con il backup.

### Edge Cases

- Il tester non aggiorna in tempo: le istruzioni spiegano di aggiornare da TestFlight senza eliminare l'app.
- Le notifiche sono negate: resta l'avviso nell'app, che invita anche a consentirle.
- L'aggiornamento automatico avviene ma l'app non viene aperta: un vecchio avviso può ancora arrivare e deve dire di aprire Turni per controllare.
- Il nome "Turni" o l'identificativo non sono disponibili: se ne scelgono altri prima del primo caricamento.
- L'archivio dei dati non si apre: l'app mostra un messaggio invece di chiudersi e non cancella nulla.
- Il volume è a zero o sono collegate le cuffie: la sveglia di sistema resta il segnale garantito.

## Requirements *(mandatory)*

### Functional Requirements

**Sveglia**

- **FR-001**: L'app NON DEVE modificare il volume scelto dall'utente, in nessuna situazione.
- **FR-002**: La sveglia DEVE suonare all'orario previsto anche in silenzioso e con il telefono bloccato.
- **FR-003**: Con i calcoli attivi, dopo stop, blocco o chiusura dell'app la sveglia DEVE tornare a suonare entro 30 secondi tramite la sveglia di sistema, finché i calcoli non sono risolti, la sveglia non è posticipata o non è passata un'ora. L'app NON DEVE riprodurre suoni propri in background; può farlo solo mentre la schermata dei calcoli è aperta.
- **FR-004**: L'app DEVE descrivere l'insistenza della sveglia prima che l'utente attivi i calcoli; l'opzione DEVE essere spenta all'inizio.

**Scadenza della beta**

- **FR-005**: La versione TestFlight DEVE mostrare la scadenza e le istruzioni per aggiornare a partire da 14 giorni prima.
- **FR-006**: Con il permesso concesso, DEVE inviare una notifica 14, 7 e 2 giorni prima, anche se l'app non viene aperta.
- **FR-007**: La data indicata NON DEVE mai essere successiva alla scadenza reale.
- **FR-008**: Gli avvisi DEVONO riferirsi alla versione installata e mancare del tutto nelle versioni distribuite in altro modo.

**Privacy, assistenza e stabilità**

- **FR-009**: L'app DEVE dichiarare le funzioni di sistema soggette a motivazione e l'assenza di raccolta dati e tracciamento.
- **FR-010**: Informativa e assistenza DEVONO essere pubbliche, in italiano e raggiungibili dall'app; l'assistenza DEVE offrire un contatto semplice.
- **FR-011**: I materiali pubblici NON DEVONO contenere dati personali non approvati dal titolare.
- **FR-012**: Se i dati non sono leggibili, l'app DEVE mostrare un errore comprensibile senza chiudersi e senza cancellarli.

**Distribuzione**

- **FR-013**: Ogni versione caricata DEVE avere un numero di build mai usato prima, la firma richiesta e la dichiarazione sulla crittografia.
- **FR-014**: DEVONO essere pronti descrizione della beta, novità da provare, note per la revisione e istruzioni per i tester.
- **FR-015**: Il link pubblico DEVE avere un numero massimo di tester scelto dal titolare.
- **FR-016**: Le istruzioni DEVONO indicare una nuova build almeno ogni 60 giorni finché la beta è attiva.
- **FR-017**: Caricamento, richiesta di revisione e attivazione del link DEVONO avvenire solo dopo l'approvazione esplicita del titolare.
- **FR-018**: La distribuzione tramite SideInstaller DEVE continuare a funzionare.

### Key Entities

- **Versione beta**: numero di versione, numero di build, data di creazione e scadenza prudenziale.
- **Avviso di scadenza**: versione a cui si riferisce, giorni mancanti, stato.

## Success Criteria *(mandatory)*

### Measurable Outcomes

- **SC-001**: Nessun problema bloccante di audit.md resta aperto al caricamento.
- **SC-002**: Il caricamento termina con zero errori e zero avvisi sulla privacy.
- **SC-003**: Su un iPhone reale, 10 sveglie di prova su 10 suonano entro 5 secondi dall'orario previsto, comprese prove in silenzioso e a telefono bloccato.
- **SC-004**: In 10 prove su 10 il volume impostato dall'utente resta invariato.
- **SC-005**: Il 100% degli avvisi previsti compare nei giorni stabiliti in una prova simulata.
- **SC-006**: Privacy e assistenza si raggiungono dall'app in non più di 3 tocchi.
- **SC-007**: Almeno 3 tester esterni su 3 installano l'app e completano una sveglia di prova seguendo solo le istruzioni.

## Assumptions

- Scelta del titolare (2027-01-02): insistenza affidata solo alla sveglia di sistema, accettando qualche secondo di pausa tra gli squilli.
- Scelta del titolare (2027-01-02): TestFlight con tester esterni; scheda, immagini e invio ad App Store sono fuori ambito.
- Ogni build scade dopo 90 giorni dal caricamento e non si rinnova: serve una build nuova.
- L'app è gratuita, solo per iPhone e solo in italiano. I tester hanno iOS 26 o successivo.
- Il titolare ha o attiverà l'iscrizione a pagamento all'Apple Developer Program; lo stato attuale non è verificato.
- Non è confermato se TestFlight richieda la dichiarazione europea (DSA) o l'indirizzo dell'informativa: si verifica in App Store Connect.
- Non si sa se le sveglie già programmate suonino dopo la scadenza: l'app non deve prometterlo.
- L'approvazione della beta dipende da Apple.
