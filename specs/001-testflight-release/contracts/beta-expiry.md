# Contratto: scadenza della beta

## Calcolo

- `testflight.sh` inserisce nell'app la data di creazione; le altre build la lasciano vuota.
- Scadenza prudenziale = data di creazione + 90 giorni. Il caricamento avviene dopo la creazione, quindi la scadenza reale non è mai precedente.
- Data vuota o non valida: nessun avviso.

## Avvisi

| Momento | Nell'app (scheda Oggi) | Notifica |
|---------|------------------------|----------|
| Più di 14 giorni | Nulla | Programmate in anticipo |
| Da 14 giorni | Avviso con data e pulsante per TestFlight | 14, 7 e 2 giorni prima, alle 18:00 |
| Notifiche negate | Anche invito a consentirle | Nessuna |

Testo della notifica:

> Turni scade il [data]. Apri TestFlight e aggiorna, altrimenti la sveglia potrebbe non suonare. Se hai già aggiornato, apri Turni.

## Regole

- Le notifiche si riprogrammano all'avvio e al rinnovo in background, sostituendo quelle della versione precedente.
- Nella beta il permesso notifiche si chiede quando si attiva la sveglia, spiegandone il motivo. Negarlo non blocca nulla.
- L'app non promette che le sveglie suonino dopo la scadenza.
