import AVFoundation
import MediaPlayer
import OSLog
import UIKit
import UserNotifications

/// Tiene viva la sveglia finché i calcoli non sono risolti.
///
/// - Il suono continua in background e a schermo bloccato (modalità audio in background).
/// - Uno squillo di sistema è sempre pronto pochi secondi più avanti e viene rimandato solo
///   finché il suono dell'app va: se l'app muore, suona lui.
/// - Fuori dall'app una notifica riporta ai calcoli.
@MainActor
final class Siren {
    static let shared = Siren()

    /// Entro quanto suona iOS se l'app smette di suonare senza preavviso.
    private static let guardDelay: TimeInterval = 25
    private static let guardRefresh: TimeInterval = 10
    private static let notificationRefresh: TimeInterval = 30

    private(set) var key: String?
    private let tone = AlarmTone()
    private let volume = VolumeKeeper()
    private var loop: Task<Void, Never>?
    private let log = Logger(subsystem: "app.turni", category: "siren")

    /// Il suono dell'app basta a svegliare? In background usa il volume dei media, che può essere
    /// a zero o finire nelle cuffie: in quei casi deve suonare iOS.
    var isAudible: Bool {
        guard tone.isPlaying else { return false }
        if UIApplication.shared.applicationState == .active { return true }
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
        center.addObserver(forName: UIApplication.willTerminateNotification, object: nil, queue: .main) { _ in
            MainActor.assumeIsolated { Siren.shared.willTerminate() }
        }
    }

    func start(key: String) {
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
        volume.release()
        ChallengeNotification.clear()
    }

    private func run(key: String) async {
        var lastGuard = Date.distantPast
        var lastNotification = Date.now
        while !Task.isCancelled {
            AlarmCenter.shared.refreshPending()
            guard AlarmCenter.shared.pending?.key == key else { return stop() }
            // Una telefonata o l'avviso di iOS possono interrompere il suono: si riprende appena possibile.
            if !tone.isPlaying { tone.play() }
            if isAudible, Date.now.timeIntervalSince(lastGuard) >= Self.guardRefresh {
                lastGuard = .now
                await AlarmCenter.shared.ringAgain(key: key, after: Self.guardDelay, backups: 1)
                guard !Task.isCancelled else { return }
                log.notice("alive background=\(UIApplication.shared.applicationState == .background)")
            }
            switch UIApplication.shared.applicationState {
            case .active:
                volume.hold()
            case .background where Date.now.timeIntervalSince(lastNotification) >= Self.notificationRefresh:
                lastNotification = .now
                ChallengeNotification.post()
            default: break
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

    private func didEnterBackground() {
        guard key != nil else { return }
        log.notice("background playing=\(self.tone.isPlaying)")
        // Un attimo dopo: durante l'uscita iOS considera l'app ancora aperta e non mostra la notifica.
        ChallengeNotification.post(after: 1)
    }

    /// L'app viene chiusa dal selettore: iOS concede pochi secondi per lasciare pronto lo squillo.
    private func willTerminate() {
        guard key != nil, let wake = AlarmCenter.shared.pending else { return }
        log.notice("terminate")
        ChallengeNotification.post(after: 1)
        AlarmCenter.shared.ringBeforeExit(wake)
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

/// Con l'app aperta riporta su il volume se viene abbassato, e alla fine rimette quello di prima.
@MainActor
private final class VolumeKeeper {
    private static let minimum: Float = 0.7
    private var view: MPVolumeView?
    private var original: Float?

    func hold() {
        let session = AVAudioSession.sharedInstance()
        // Mai con le cuffie: sarebbe pericoloso per l'udito.
        guard session.currentRoute.outputs.allSatisfy({ $0.portType == .builtInSpeaker }) else { return }
        if view == nil {
            let new = MPVolumeView(frame: CGRect(x: -200, y: -200, width: 100, height: 40))
            new.alpha = 0.01
            UIApplication.shared.connectedScenes.compactMap { ($0 as? UIWindowScene)?.windows.first }.first?
                .addSubview(new)
            view = new
        }
        guard session.outputVolume < Self.minimum else { return }
        if original == nil { original = session.outputVolume }
        slider?.value = Self.minimum
        slider?.sendActions(for: .valueChanged)
    }

    func release() {
        if let original {
            slider?.value = original
            slider?.sendActions(for: .valueChanged)
        }
        original = nil
        view?.removeFromSuperview()
        view = nil
    }

    private var slider: UISlider? { view?.subviews.compactMap { $0 as? UISlider }.first }
}
