# Contratto: `scripts/testflight.sh`

| Comando | Effetto | Azione esterna |
|---------|---------|----------------|
| `testflight.sh prepara` | Genera il progetto, esegue i test, crea e controlla archivio ed esportazione firmata | Xcode può creare profili nell'account sviluppatore |
| `testflight.sh carica` | Carica su App Store Connect l'archivio già controllato | Sì: solo dopo conferma del titolare |

Lo script non richiede la revisione, non invita tester e non attiva il link pubblico.

## Controlli di `prepara`

Si ferma con codice diverso da zero e un messaggio in italiano se:
- ci sono modifiche senza commit o manca `DEVELOPMENT_TEAM`;
- i test falliscono;
- la build è già stata caricata (tag `testflight-<versione>-<build>`);
- versione o build nell'app non coincidono con `project.yml`;
- manca `PrivacyInfo.xcprivacy`, la dichiarazione sulla crittografia o la data della beta;
- `UIBackgroundModes` contiene `audio`.

## Controlli di `carica`

- L'archivio deve corrispondere al commit corrente e avere meno di 7 giorni, per non accorciare troppo la durata indicata.
- A caricamento riuscito crea il tag locale, non fa push e mostra la data entro cui preparare la build successiva (60 giorni).

## Modifica a `scripts/pubblica.sh`

- Legge versione e build da `project.yml` e si ferma se la versione non supera l'ultima in `turni.json`.
- Non inserisce la data della beta: le versioni SideInstaller non mostrano avvisi.
- Comandi, formato di `turni.json` e IPA non firmato restano invariati.
