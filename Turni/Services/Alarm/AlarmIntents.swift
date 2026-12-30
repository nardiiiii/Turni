import AppIntents
import UIKit

/// Stop di sistema premuto senza aver risolto i calcoli: il suono passa subito all'app, in background.
/// Se iOS non lo permette, la sveglia riparte dopo pochi secondi.
/// iOS non permette di togliere lo stop: anche lui, come Risolvi, prova ad aprire i calcoli.
/// Il suono parte prima, così funziona anche col telefono bloccato.
struct RingAgainIntent: LiveActivityIntent, AudioPlaybackIntent {
    static let title: LocalizedStringResource = "Ferma sveglia"
    static let isDiscoverable = false
    static let supportedModes: IntentModes = [.background, .foreground(.dynamic)]

    @Parameter(title: "Sveglia") var key: String

    init() {}
    init(key: String) { self.key = key }

    @MainActor func perform() async throws -> some IntentResult {
        let center = AlarmCenter.shared
        center.refreshPending()
        guard center.pending?.key == key else { return .result() }
        Siren.shared.start(key: key)
        if !Siren.shared.isAudible { await center.ringAgain(key: key, after: 3) }
        if UIApplication.shared.applicationState != .active {
            // Se l'app non si apre (telefono bloccato) restano il suono e la notifica; se si apre viene annullata.
            ChallengeNotification.post(after: 3)
            try? await continueInForeground(alwaysConfirm: false)
        }
        return .result()
    }
}

/// Apre l'app sulla schermata dei calcoli.
struct SolveAlarmIntent: LiveActivityIntent {
    static let title: LocalizedStringResource = "Risolvi i calcoli"
    static let isDiscoverable = false
    static let openAppWhenRun = true

    @Parameter(title: "Sveglia") var key: String

    init() {}
    init(key: String) { self.key = key }

    @MainActor func perform() async throws -> some IntentResult {
        AlarmCenter.shared.refreshPending()
        return .result()
    }
}

struct SnoozeAlarmIntent: LiveActivityIntent {
    static let title: LocalizedStringResource = "Posticipa sveglia"
    static let isDiscoverable = false

    @Parameter(title: "Sveglia") var key: String

    init() {}
    init(key: String) { self.key = key }

    @MainActor func perform() async throws -> some IntentResult {
        await AlarmCenter.shared.snooze(key: key)
        return .result()
    }
}
