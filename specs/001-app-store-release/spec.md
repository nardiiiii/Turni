# Feature Specification: Pubblicazione di Turni su App Store

**Feature Branch**: `001-app-store-release`

**Created**: 2027-01-02

**Status**: Draft

**Input**: User description: "vorrei pubblicare l'app su app store, verificare se è tutto in regola per quello che chede come requisti e vedi se bisogna sistemare qualcosa"

Le prove raccolte sull'app attuale sono in [audit.md](audit.md).

## User Scenarios & Testing *(mandatory)*

### User Story 1 - L'app rispetta le regole di App Store (Priority: P1)

Chi pubblica Turni vuole inviare una versione priva di violazioni note, senza perdere la funzione principale: svegliarsi in base al turno.

**Why this priority**: senza queste correzioni l'invio può essere bloccato al caricamento o respinto in revisione.

**Independent Test**: ripetere i controlli di audit.md sulla versione candidata e provare la sveglia su un iPhone reale.

**Acceptance Scenarios**:

1. **Given** una sveglia con calcoli che sta suonando, **When** l'utente abbassa il volume con i tasti, **Then** l'app non lo rialza.
2. **Given** la versione candidata, **When** viene caricata, **Then** supera i controlli automatici senza segnalazioni sulla privacy.
3. **Given** il permesso sveglie o notifiche negato, **When** l'utente usa calendario, riepilogo e backup, **Then** tutto funziona e l'app spiega cosa manca alla sveglia.
4. **Given** una sveglia con calcoli, **When** l'utente preme stop, blocca il telefono o chiude l'app, **Then** l'app non emette suoni in background e la sveglia di sistema torna a suonare entro 30 secondi.
5. **Given** una sveglia con calcoli che sta suonando, **When** l'utente risolve tutti i calcoli, **Then** la sveglia si spegne e non suona più per quel turno.
6. **Given** i calcoli disattivati, **When** l'utente apre le impostazioni della sveglia, **Then** legge che la sveglia tornerà a suonare finché non li risolve, prima di attivarli.

---

### User Story 2 - L'utente sa come sono trattati i suoi dati (Priority: P2)

Chi scarica Turni può leggere l'informativa sulla privacy e trovare un contatto per l'assistenza, sia nell'app sia nella scheda di App Store.

**Why this priority**: l'informativa è obbligatoria in entrambi i posti e oggi manca.

**Independent Test**: partire dall'app appena installata e raggiungere informativa e assistenza.

**Acceptance Scenarios**:

1. **Given** l'app aperta, **When** l'utente cerca l'informativa, **Then** la raggiunge in non più di 3 tocchi.
2. **Given** la pagina pubblica dell'informativa, **When** viene aperta senza accesso ad alcun account, **Then** spiega quali dati restano sul dispositivo, come eliminarli e come contattare lo sviluppatore.

---

### User Story 3 - La scheda di App Store è completa (Priority: P3)

Chi pubblica dispone di testi, immagini e risposte pronti per compilare la scheda e inviare l'app in revisione.

**Why this priority**: serve per l'invio, ma dipende dal comportamento definitivo dell'app.

**Independent Test**: compilare la scheda usando solo il materiale preparato e verificare che non resti alcun campo obbligatorio vuoto.

**Acceptance Scenarios**:

1. **Given** il materiale preparato, **When** si compila la scheda, **Then** tutti i campi obbligatori hanno un contenuto.
2. **Given** le immagini della scheda, **When** si confrontano con l'app, **Then** mostrano schermate reali della versione inviata, senza dati personali.
3. **Given** le note per la revisione, **When** il revisore le segue, **Then** fa suonare una sveglia di prova senza dover creare turni.

### Edge Cases

- Il nome "Turni" è già usato: si adotta un nome alternativo di massimo 30 caratteri, mantenendo "Turni" sotto l'icona se possibile.
- L'identificativo dell'app non è registrabile: se ne sceglie un altro; chi ha già l'app trasferisce i dati con il backup.
- L'archivio dei dati non si apre: l'app mostra un messaggio comprensibile invece di chiudersi e non cancella nulla.
- Il volume è a zero o sono collegate le cuffie: la sveglia di sistema resta il segnale garantito.
- L'invio avviene da aprile 2027: valgono i nuovi requisiti, comprese le immagini per iPhone Duo.

## Requirements *(mandatory)*

### Functional Requirements

**Sveglia**

- **FR-001**: L'app NON DEVE modificare il volume scelto dall'utente, in nessuna situazione.
- **FR-002**: La sveglia DEVE continuare a suonare all'orario previsto anche in silenzioso e con il telefono bloccato.
- **FR-003**: Con i calcoli attivi, dopo stop, blocco o chiusura dell'app la sveglia DEVE tornare a suonare entro 30 secondi tramite nuovi squilli della sveglia di sistema, finché i calcoli non sono risolti, la sveglia non è posticipata o non è passata un'ora. L'app NON DEVE riprodurre suoni propri in background; può farlo solo mentre la schermata dei calcoli è aperta.
- **FR-004**: L'app DEVE descrivere l'insistenza della sveglia prima che l'utente attivi i calcoli; l'opzione DEVE essere disattivata finché l'utente non la sceglie.

**Privacy e assistenza**

- **FR-005**: L'app DEVE dichiarare le funzioni di sistema soggette a motivazione e l'assenza di raccolta dati e tracciamento.
- **FR-006**: L'informativa DEVE essere pubblica, in italiano e raggiungibile dall'app e dalla scheda.
- **FR-007**: DEVE esistere una pagina pubblica di assistenza con un modo semplice per contattare lo sviluppatore.
- **FR-008**: I materiali pubblici NON DEVONO contenere dati personali che l'utente non abbia approvato.

**Stabilità e invio**

- **FR-009**: Se i dati non sono leggibili, l'app DEVE mostrare un errore comprensibile senza chiudersi e senza cancellarli.
- **FR-010**: Ogni versione inviata DEVE avere un numero di versione coerente e un numero di build mai usato prima.
- **FR-011**: La versione candidata DEVE essere firmata per App Store e dichiarare l'eventuale uso di crittografia.
- **FR-012**: La distribuzione attuale tramite SideInstaller DEVE continuare a funzionare.

**Scheda**

- **FR-013**: DEVONO essere pronti nome, sottotitolo, descrizione, parole chiave, categoria, immagini, note per la revisione e risposte su età, privacy e crittografia.
- **FR-014**: Descrizione e note DEVONO spiegare che cosa distingue Turni da un semplice timer: la sveglia segue il calendario dei turni.
- **FR-015**: L'invio in revisione DEVE avvenire solo dopo l'approvazione esplicita del titolare.

## Success Criteria *(mandatory)*

### Measurable Outcomes

- **SC-001**: Nessun problema bloccante di audit.md resta aperto al momento dell'invio.
- **SC-002**: Il caricamento termina con zero errori e zero avvisi sulla privacy.
- **SC-003**: Su un iPhone reale, 10 sveglie di prova su 10 suonano entro 5 secondi dall'orario previsto, comprese prove in silenzioso e a telefono bloccato.
- **SC-004**: In 10 prove su 10 il volume impostato dall'utente resta invariato.
- **SC-005**: Informativa e assistenza si raggiungono dall'app in non più di 3 tocchi.
- **SC-006**: Il 100% dei campi obbligatori della scheda è compilato prima dell'invio.
- **SC-007**: L'app ottiene l'approvazione e diventa scaricabile da App Store.

## Assumptions

- Scelta del titolare (2027-01-02): insistenza affidata solo alla sveglia di sistema, accettando qualche secondo di pausa tra gli squilli.
- L'app è gratuita, senza acquisti né pubblicità, solo per iPhone e solo in italiano.
- Il titolare ha o attiverà l'iscrizione a pagamento all'Apple Developer Program; lo stato attuale non è verificato.
- Il titolare dichiara personalmente se è un operatore commerciale ai fini delle regole europee (DSA). Chi lo è deve rendere pubblici indirizzo, telefono ed email.
- La disponibilità del nome e dell'identificativo si verifica solo dall'account sviluppatore.
- L'approvazione finale dipende da Apple: le correzioni riducono il rischio, non lo azzerano.
- Traduzioni, versione iPad e nuove funzioni sono fuori ambito.
