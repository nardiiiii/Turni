import AppIntents
import UIKit

/// Stop di sistema premuto senza aver risolto i calcoli: il suono passa subito all'app, in background.
/// Se iOS non lo permette, la sveglia riparte dopo pochi secondi.
/// Non apre l'app, così funziona anche col telefono bloccato.
struct RingAgainIntent: LiveActivityIntent, AudioPlaybackIntent {
    static let title: LocalizedStringResource = "Ferma sveglia"
    static let isDiscoverable = false

    @Parameter(title: "Sveglia") var key: String

    init() {}
    init(key: String) { self.key = key }

    @MainActor func perform() async throws -> some IntentResult {
        let center = AlarmCenter.shared
        center.refreshPending()
        guard center.pending?.key == key else { return .result() }
        Siren.shared.start(key: key)
        if !Siren.shared.isAudible { await center.ringAgain(key: key, after: 3) }
        if UIApplication.shared.applicationState != .active { ChallengeNotification.post() }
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
