# Turni

App iOS per segnare i turni di lavoro, contare ore e straordinari e far suonare la sveglia in base al turno. Nativa (SwiftUI, SwiftData, AlarmKit, iOS 26+), senza account e senza server: i dati restano sul tuo iPhone.

- **App** (`Turni/`): schermate, calcolo delle ore, sveglie e backup.
- **Test** (`TurniTests/`): controlli automatici su orari, sveglie e backup.

## Funzioni

- **Oggi:** turno in corso, tempo che manca, prossima sveglia e prossimi giorni
- **Calendario:** assegni i turni con un tocco; per ogni giorno puoi aggiungere nota, straordinario e un orario di sveglia diverso
- **Rotazione:** ripete una sequenza di turni per tutto il periodo che scegli
- **Riepilogo:** ore del mese e delle settimane, giorni lavorati e di riposo, straordinari e media per turno
- **Sveglia:** segue il turno del giorno, può suonare anche nei giorni di riposo o ferie e funziona anche in silenzioso; puoi posticiparla o dover risolvere dei calcoli per spegnerla
- **Tipi di turno:** nome, sigla, colore, orario, pausa e giorni liberi, anche per i turni a cavallo della mezzanotte
- **Backup:** esporta e importa tutti i dati in un solo file

## Installare l'app senza App Store

L'IPA è **non firmato**: lo firma l'app che lo installa.

**URL della sorgente:** `https://raw.githubusercontent.com/nardiiiii/Turni/main/turni.json`

**IPA diretto:** https://github.com/nardiiiii/Turni/releases/latest/download/Turni.ipa

### SideInstaller

1. Su iPhone apri SideInstaller e vai in **Tools → Sources**.
2. Aggiungi l'URL della sorgente.
3. Apri la sorgente **Turni** e installa l'app.
4. Per aggiornare, torna nella sorgente e installa la nuova versione.

## Sviluppo rapido

Servono Xcode e [XcodeGen](https://github.com/yonaskolb/XcodeGen).

```sh
brew install xcodegen
xcodegen                 # crea il progetto Xcode
open Turni.xcodeproj
```

Per provarla su un iPhone crea `Config/Local.xcconfig`, escluso da git, con una riga: `DEVELOPMENT_TEAM = IL_TUO_TEAM_ID`.

## Limiti noti

- Richiede iOS 26 o successivo.
- Con un Apple ID gratuito la firma dura 7 giorni, poi va rinnovata.
- Le sveglie sono programmate fino a 30 giorni avanti: apri l'app ogni tanto per aggiungere le successive.
- Il file di backup non è protetto da password.
- L'app è solo in italiano e considera le festività nazionali italiane.

## Pubblicare una nuova versione

Prima salva le modifiche con un commit e caricale su GitHub, poi:

```sh
scripts/pubblica.sh prepara "Novità della versione"   # compila l'IPA e controlla che non ci siano dati personali
scripts/pubblica.sh pubblica                          # crea la release e aggiorna la sorgente
```

## Note

Progetto personale, non affiliato ad Apple o a SideInstaller.
