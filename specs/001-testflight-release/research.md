# Research: Distribuzione di Turni con TestFlight

## 1. Insistenza senza audio in background

**Decision**: usare solo gli squilli di AlarmKit.
- **Stop**: l'intent riprogramma il primo squillo dopo 15 secondi, seguito da 8 riserve ogni 30 secondi.
- **Calcoli aperti**: suona l'app; uno squillo di guardia resta 25 secondi avanti e viene rinnovato ogni 10.
- **Blocco o uscita**: il suono dell'app si ferma e il primo squillo viene programmato dopo 10 secondi, con le riserve.
- **Chiusura forzata**: suonano gli squilli già programmati.
- Nessuno squillo oltre un'ora dalla sveglia.

**Rationale**: la sveglia di sistema supera silenzioso e Full Immersion e non dipende dal processo dell'app. Oggi le riserve distano 60 secondi: portarle a 30 rispetta FR-003 anche se l'intent non parte. Il loro numero non cambia, quindi non aumenta il consumo del limite di sveglie di iOS.

**Alternatives considered**:
- Audio in background: escluso dalla scelta B.
- Ripetizione nativa con conto alla rovescia: richiede un'estensione widget e non obbliga a risolvere i calcoli.
- `ringBeforeExit` alla chiusura: blocca il thread principale ed è superfluo con gli squilli già programmati.

**Da provare su iPhone reale**: se l'intent di stop viene eseguito dopo la chiusura dal selettore. La documentazione letta non lo chiarisce.

## 2. Volume

**Decision**: eliminare `VolumeKeeper` e MediaPlayer senza sostituti.

**Rationale**: la regola 2.5.9 vieta di alterare i tasti del volume. Se il suono dell'app è basso, lo squillo di guardia non va rinnovato: quello di sistema torna quindi a suonare. Resta il controllo in sola lettura del volume e dell'uscita audio.

**Alternatives considered**: avviso a schermo che invita ad alzare il volume; non necessario.

## 3. Manifesto privacy

**Decision**: `PrivacyInfo.xcprivacy` con UserDefaults e motivo `CA92.1`, tracciamento falso, nessun dominio e nessun dato raccolto.

**Rationale**: la documentazione Apple descrive CA92.1 come accesso a informazioni disponibili solo all'app stessa, che è il nostro caso. Nel codice non risultano altre API della stessa categoria.

**Alternatives considered**: `1C8F.1`, riservato agli App Group, che Turni non usa.

## 4. Crittografia

**Decision**: `ITSAppUsesNonExemptEncryption` = falso.

**Rationale**: Apple indica NO per chi non usa crittografia o usa solo quella esente. Evita il questionario a ogni caricamento.

**Alternatives considered**: rispondere ogni volta in App Store Connect.

## 5. Pagine pubbliche

**Decision**: pagine HTML statiche in `docs/`, pubblicate con GitHub Pages: presentazione, privacy, assistenza e guida per i tester. L'app le apre dal menu della scheda Turni.

**Rationale**: nessun costo né server. Scheda Turni, menu e voce fanno 3 tocchi, come chiede SC-006. Pages oggi non è attivo.

**Alternatives considered**: README come informativa, poco chiaro per gli utenti; sito dedicato, sproporzionato.

**Contatto**: GitHub Issues richiede un account, quindi è consigliata anche un'email dedicata. Non si pubblica alcun indirizzo senza approvazione.

## 6. Archivio illeggibile

**Decision**: sostituire `fatalError` con una schermata che spiega il problema e offre Riprova e Assistenza. Nessuna cancellazione.

**Rationale**: `AlarmCenter` senza archivio conserva già le sveglie programmate.

**Alternatives considered**: archivio vuoto temporaneo; farebbe credere all'utente di aver perso i dati.

## 7. Versione e invio

**Decision**: `project.yml` è l'unica fonte di versione e build, e `pubblica.sh` la legge da lì. Un nuovo `testflight.sh` crea l'archivio firmato, lo controlla e lo carica in due comandi separati. Prima versione proposta: 1.1.0, build 6.

**Rationale**: l'ultima uscita è la 1.0.4 (5). Xcode supporta il metodo `app-store-connect` con destinazione `export` o `upload`. Il Team ID resta in `Local.xcconfig`.

**Alternatives considered**: caricamento manuale da Xcode, meno ripetibile; fastlane, dipendenza inutile per una sola app.

## 8. Scadenza della beta

**Decision**: lo script inserisce nell'app la data di creazione; la scadenza mostrata è 90 giorni dopo. Avviso nella scheda Oggi da 14 giorni prima e notifiche locali a 14, 7 e 2 giorni.

**Rationale**: la data di creazione precede sempre il caricamento, quindi l'avviso può essere in anticipo ma mai in ritardo. Non servono rete né server. Le notifiche locali arrivano anche a chi non apre l'app.

**Alternatives considered**:
- Riconoscere TestFlight durante l'esecuzione: non fornisce la data di caricamento.
- Controllo della versione online: aggiungerebbe connessioni di rete a un'app che non ne ha.
- Solo aggiornamenti automatici: l'utente può averli disattivati.

**Da provare**: se le sveglie già programmate suonano dopo la scadenza. Finché non è noto, l'app non lo promette.

## 9. Tipo di tester

**Decision**: gruppo interno per il titolare, poi gruppo esterno con link pubblico e limite di tester.

**Rationale**: i tester interni devono far parte del team in App Store Connect; gli esterni no, fino a 10.000. La prima build di ogni versione per gli esterni passa dalla revisione di Apple.

**Alternatives considered**: solo inviti via email, che obbligano a raccogliere gli indirizzi.
