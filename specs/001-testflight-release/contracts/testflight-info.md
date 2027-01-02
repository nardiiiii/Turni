# Contratto: informazioni per TestFlight

Testi in `testflight/`, in italiano.

| Voce | Contenuto | Stato |
|------|-----------|-------|
| Nome dell'app | "Turni" o "Turni: calendario e sveglia" | Disponibilità da verificare |
| Descrizione della beta | Obbligatoria per i tester esterni | Da scrivere |
| Cosa provare | Sveglia, stop, calcoli, aggiornamento | Da scrivere |
| Email per i commenti e l'assistenza | `supporto@notifyapp.it`, indicata come "Assistenza di Turni" | Approvata il 2027-01-02 |
| Contatti per la revisione | Solo in App Store Connect, mai nel repository | Inserisce il titolare |
| URL privacy | `https://nardiiiii.github.io/Turni/privacy.html` | Attivo dopo GitHub Pages |
| Limite del link | 50 tester | Approvato il 2027-01-02 |

Immagini e scheda App Store non servono.

## Informativa: contenuti

- Turni, note, straordinari e impostazioni restano sul dispositivo; l'app non li invia allo sviluppatore.
- Nell'app nessun account, pubblicità, statistica o tracciamento.
- TestFlight è gestito da Apple e può fornire allo sviluppatore dati sui tester, arresti anomali e commenti inviati.
- I backup del dispositivo possono includere i dati dell'app; il file esportato non è protetto da password.
- Come eliminare i dati e revocare i permessi.
- Titolare del trattamento: Offcenter SRL (approvato il 2027-01-02).
- Contatto e data di aggiornamento.

## Note per la revisione

- La sveglia segue il calendario dei turni: è ciò che distingue l'app da un timer.
- Prova rapida: Sveglia, attiva "Sveglia automatica", consenti, "Fai suonare una prova tra 10 secondi".
- I calcoli sono facoltativi e spenti all'inizio; dopo stop la sveglia ritorna per scelta dell'utente, al massimo per un'ora.
- Nessun accesso richiesto.

## Guida per i tester (`docs/`)

1. iOS 26 o successivo e app TestFlight gratuita.
2. Apri il link, accetta e installa.
3. Attiva gli aggiornamenti automatici in TestFlight.
4. Consenti sveglie e notifiche, poi fai suonare una prova.
5. Chi usa la versione SideInstaller esporta prima un backup e lo importa in quella nuova.
6. Se la versione scade, aggiorna da TestFlight senza eliminare l'app.
7. Durante la beta tieni una seconda sveglia per gli impegni importanti.
