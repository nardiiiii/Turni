# Quickstart: verifica della versione candidata

Comandi dalla cartella principale. Comportamenti attesi: [alarm-behavior.md](contracts/alarm-behavior.md).

## Prerequisiti

- Xcode 27.3, XcodeGen e simulatore iPhone 15 Pro.
- `Config/Local.xcconfig` con il proprio team.
- iPhone reale per le sveglie; Apple Developer Program per l'invio.

## 1. Test automatici

```sh
xcodegen
SIM=$(xcrun simctl list devices available | grep -F "iPhone 15 Pro (" | grep -oE '[0-9A-F-]{36}' | head -1)
xcodebuild -project Turni.xcodeproj -scheme Turni -destination "id=$SIM" test
```

Atteso: `TEST SUCCEEDED`, compresi i test sui tempi degli squilli.

## 2. Controlli statici

```sh
grep -rnE "MPVolumeView|import MediaPlayer|AudioPlaybackIntent|fatalError" Turni   # nessun risultato
plutil -lint Turni/PrivacyInfo.xcprivacy Config/Info.plist                         # OK
```

## 3. Sveglia su iPhone reale

Installa con `scripts/deploy.sh`, attiva i calcoli e usa la prova da 10 secondi.

| Prova | Atteso |
|-------|--------|
| Silenzioso e telefono bloccato | Suona entro 5 s dall'orario |
| Stop | Torna entro 30 s |
| Blocco durante i calcoli | Silenzio, poi sveglia di iOS entro 30 s |
| Chiusura dal selettore durante i calcoli | Torna entro 30 s |
| Stop dopo la chiusura dal selettore | Torna entro 30 s |
| Tasti volume durante i calcoli | Il volume resta quello scelto |
| Calcoli risolti | Nessuno squillo nei 10 minuti successivi |
| Calcoli disattivati, poi stop | Si spegne |
| Notifiche negate | La sveglia torna comunque |

Ripeti fino a 10 sveglie e 10 prove del volume, come richiesto da SC-003 e SC-004.

## 4. Privacy, assistenza e permessi

- Turni → menu → Privacy, e poi Assistenza: pagine aperte in 3 tocchi.
- Apri le pagine in una finestra privata: nessun accesso richiesto.
- Nega le sveglie: calendario, riepilogo e backup funzionano.

## 5. Archivio illeggibile

Su un simulatore usa e getta, rendi illeggibile il file dei dati: compare la schermata di errore, l'app resta aperta e il file non cambia. Ripristinandolo, Riprova riapre i dati.

## 6. Scadenza della beta

- I test coprono date a 15, 14, 7, 2 e 0 giorni, data assente e data non valida.
- Sul simulatore, con una data di creazione di 80 giorni fa, la scheda Oggi mostra l'avviso.
- Una build senza data non mostra avvisi e non programma notifiche di scadenza.

## 7. TestFlight

```sh
scripts/testflight.sh prepara
scripts/testflight.sh carica     # solo dopo conferma
```

Atteso: zero errori e zero avvisi sulla privacy. Poi, in App Store Connect:
1. prova con il gruppo interno;
2. completa le informazioni di [testflight-info.md](contracts/testflight-info.md);
3. richiedi la revisione e attiva il link con il limite scelto, dopo conferma;
4. fai seguire la guida ad almeno 3 tester esterni (SC-007);
5. segna la data della build successiva, entro 60 giorni.

## 8. SideInstaller

`scripts/pubblica.sh prepara "Novità"` deve ancora creare IPA e `turni.json` validi, senza data della beta.
