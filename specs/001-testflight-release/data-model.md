# Data Model: Distribuzione di Turni con TestFlight

Nessuna modifica ai dati salvati (`ShiftTemplate`, `ShiftEntry`, `AlarmSettings`) né al formato del backup.

## Sveglia programmata (`Wake`, esistente)

| Campo | Uso |
|-------|-----|
| `key` | Identifica la sveglia |
| `fireDate` | Orario previsto; con il posticipo diventa il nuovo orario |
| `challenge`, `snooze` | Opzioni attive al momento della programmazione |
| `ringIDs` | Squilli di sistema programmati |
| `isSnoozed` | Sveglia posticipata |

**Regole**
- Ogni squillo cade entro `fireDate` + 3600 secondi.
- Prima si programmano i nuovi squilli, poi si annullano i vecchi.
- Una sveglia risolta viene rimossa con tutti i suoi squilli.

### Stati con i calcoli attivi

| Stato | Evento | Nuovo stato | Effetto |
|-------|--------|-------------|---------|
| Programmata | Arriva l'orario | In allarme | Suona iOS |
| In allarme | Stop | In attesa | Squillo dopo 15 s, poi riserve |
| In allarme / In attesa | Apertura dell'app | Calcoli aperti | Suona l'app, con squillo di guardia |
| Calcoli aperti | Blocco o uscita | In attesa | L'app tace; squillo dopo 10 s, poi riserve |
| Calcoli aperti / In attesa | Chiusura forzata | In attesa | Restano gli squilli programmati |
| In attesa | Arriva lo squillo | In allarme | Suona iOS |
| Qualsiasi, dopo l'orario | Posticipa | Programmata | Nuovo orario |
| Calcoli aperti | Tutti risolti | Rimossa | Squilli annullati |
| Qualsiasi, dopo l'orario | Passa un'ora | Rimossa | Nessun nuovo squillo |

## Archivio (stato all'avvio, non salvato)

- **Disponibile**: app normale.
- **Illeggibile**: schermata di errore; Riprova ritenta l'apertura. I file non vengono toccati.

## Versione

| Campo | Regola |
|-------|--------|
| `MARKETING_VERSION` | Tre numeri; maggiore dell'ultima pubblicata sullo stesso canale |
| `CURRENT_PROJECT_VERSION` | Intero crescente, mai riutilizzato dopo un caricamento |

## Scadenza della beta (calcolata, non salvata)

| Campo | Regola |
|-------|--------|
| Data di creazione | Presente solo nelle build TestFlight |
| Scadenza | Data di creazione + 90 giorni |
| Avvisi | 14, 7 e 2 giorni prima; quelli già passati si saltano |

Stati: **assente** (altre build), **valida**, **in scadenza** (14 giorni o meno). Dettagli in [beta-expiry.md](contracts/beta-expiry.md).
