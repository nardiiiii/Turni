# Contratto: comportamento della sveglia

## Garanzie

1. L'app non scrive mai il volume di sistema.
2. L'app riproduce suoni solo quando è attiva in primo piano con i calcoli aperti.
3. Con i calcoli attivi, stop, blocco e chiusura portano a un nuovo squillo entro 30 secondi.
4. Risolvere i calcoli annulla tutti gli squilli di quella sveglia.
5. Nessuno squillo oltre un'ora dall'orario previsto o posticipato.
6. Con i calcoli disattivati, stop spegne la sveglia.

## Tempi

| Costante | Valore |
|----------|--------|
| Primo squillo dopo stop | 15 s |
| Primo squillo dopo blocco o uscita | 10 s |
| Squillo di guardia / rinnovo | 25 s / 10 s |
| Intervallo e numero delle riserve | 30 s / 8 |
| Limite | 3600 s |

## Testo prima dell'attivazione

Visibile anche con l'opzione spenta:

> Per spegnere la sveglia dovrai risolvere dei calcoli. Se premi stop, blocchi il telefono o chiudi l'app, torna a suonare dopo pochi secondi. Si arrende dopo un'ora.

## Notifica

Una sola notifica locale dopo stop o uscita, rimossa all'apertura. È facoltativa: senza permesso la sveglia funziona comunque.
