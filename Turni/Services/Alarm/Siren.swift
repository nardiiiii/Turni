import AVFoundation
import OSLog
import UIKit
import UserNotifications

/// Tiene viva la sveglia finché i calcoli non sono risolti.
///
/// - Il suono dell'app si sente solo a schermo aperto, con volume alto e senza cuffie: mai in background.
/// - A schermo aperto uno squillo di sistema viene rinnovato in continuo; fuori dall'app ci pensa iOS.
/// - Uscendo dall'app lo squillo di sistema è già pronto e una notifica riporta ai calcoli.
@MainActor
final class Siren {
    static let shared = Siren()

    private(set) var key: String?
    private let tone = AlarmTone()
    private var loop: Task<Void, Never>?
    private let log = Logger(subsystem: "app.turni", category: "siren")

    /// Il suono dell'app basta a svegliare solo se si sente: volume alto e uscita dal solo altoparlante.
    var isAudible: Bool {
        guard tone.isPlaying else { return false }
        let session = AVAudioSession.sharedInstance()
        return session.outputVolume >= 0.4
            && session.currentRoute.outputs.allSatisfy { $0.portType == .builtInSpeaker }
    }

    private init() {
        let center = NotificationCenter.default
        center.addObserver(forName: UIApplication.didEnterBackgroundNotification, object: nil, queue: .main) { _ in
            MainActor.assumeIsolated { Siren.shared.didEnterBackground() }
        }
        center.addObserver(forName: UIApplication.didBecomeActiveNotification, object: nil, queue: .main) { _ in
            MainActor.assumeIsolated { Siren.shared.didBecomeActive() }
        }
    }

    func start(key: String) {
        // Chiamarlo crea comunque `shared`: gli osservatori faranno partire il suono quando l'app torna attiva.
        guard UIApplication.shared.applicationState == .active else { return }
        tone.play()
        guard self.key != key || loop == nil else { return }
        self.key = key
        loop?.cancel()
        log.notice("start playing=\(self.tone.isPlaying)")
        loop = Task { [weak self] in await self?.run(key: key) }
    }

    func stop() {
        guard key != nil else { return }
        log.notice("stop")
        key = nil
        loop?.cancel()
        loop = nil
        tone.stop()
        ChallengeNotification.clear()
    }

    private func run(key: String) async {
        var nextGuard = Date.distantPast
        var wasAudible = false
        while !Task.isCancelled {
            AlarmCenter.shared.refreshPending()
            guard AlarmCenter.shared.pending?.key == key else { return stop() }
            // Una telefonata o l'avviso di iOS possono interrompere il suono: si riprende appena possibile.
            if !tone.isPlaying { tone.play() }
            let audible = isAudible
            if audible != wasAudible { nextGuard = .distantPast; wasAudible = audible }
            if Date.now >= nextGuard {
                if audible {
                    nextGuard = Date.now.addingTimeInterval(AlarmPlanner.guardRefresh)
                    await AlarmCenter.shared.ringAgain(key: key, after: AlarmPlanner.guardDelay, backups: 1)
                } else {
                    // Suono troppo basso o in cuffia: ci pensa iOS, con tutte le riserve.
                    // Si rinnova poco prima dell'ultima: tra due squilli non passano mai più di 30 secondi.
                    nextGuard = Date.now.addingTimeInterval(
                        AlarmPlanner.afterExit + AlarmPlanner.backupInterval * (Double(AlarmPlanner.backupCount) - 0.5))
                    await AlarmCenter.shared.ringAgain(key: key, after: AlarmPlanner.afterExit)
                }
                guard !Task.isCancelled else { return }
            }
            try? await Task.sleep(for: .seconds(1))
        }
    }

    /// Quando la sveglia suona con l'app in background resta l'avviso di iOS: si subentra solo all'apertura.
    private func didBecomeActive() {
        ChallengeNotification.clear()
        AlarmCenter.shared.refreshPending()
        if let wake = AlarmCenter.shared.pending { start(key: wake.key) }
    }

    /// Fuori dall'app il suono si ferma e lo squillo di sistema prende il suo posto.
    private func didEnterBackground() {
        guard let key else { return }
        log.notice("background playing=\(self.tone.isPlaying)")
        // Un attimo dopo: durante l'uscita iOS considera l'app ancora aperta e non mostra la notifica.
        ChallengeNotification.post(after: 1)
        let running = loop
        self.key = nil
        running?.cancel()
        loop = nil
        tone.stop()
        BackgroundWork.run {
            await running?.value
            guard Siren.shared.key == nil else { return } // Già rientrati: niente squillo di sistema.
            await AlarmCenter.shared.ringAgain(key: key, after: AlarmPlanner.afterExit)
        }
    }
}

/// Notifica che riporta alla schermata dei calcoli.
enum ChallengeNotification {
    private static let id = "challenge"

    static func requestAuthorization() async {
        _ = try? await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound])
    }

    static func post(after delay: TimeInterval? = nil) {
        let content = UNMutableNotificationContent()
        content.title = "La sveglia è ancora attiva"
        content.body = "Tocca qui e risolvi i calcoli per spegnerla."
        let trigger = delay.map { UNTimeIntervalNotificationTrigger(timeInterval: $0, repeats: false) }
        UNUserNotificationCenter.current().add(UNNotificationRequest(identifier: id, content: content, trigger: trigger))
    }

    static func clear() {
        let center = UNUserNotificationCenter.current()
        center.removePendingNotificationRequests(withIdentifiers: [id])
        center.removeDeliveredNotifications(withIdentifiers: [id])
    }
}
