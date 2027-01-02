import BackgroundTasks
import SwiftData
import SwiftUI

@main
struct TurniApp: App {
    @State private var container: ModelContainer?
    @Environment(\.scenePhase) private var scenePhase

    init() {
        let opened = Self.openContainer()
        _container = State(initialValue: opened)
        // Disponibile anche quando iOS avvia l'app in background per una sveglia.
        AlarmCenter.shared.container = opened
    }

    var body: some Scene {
        WindowGroup {
            Group {
                if let container {
                    ContentView()
                        .modelContainer(container)
                } else {
                    StorageErrorView(retry: retry)
                }
            }
            .environment(\.locale, .it)
            .environment(\.calendar, .app)
            // Gli avvisi seguono la versione installata, anche se i dati non si aprono.
            .onChange(of: scenePhase, initial: true) { _, phase in
                if phase == .active { Task { await BetaExpiry.refreshReminders() } }
            }
        }
        .backgroundTask(.appRefresh(AlarmRefresh.identifier)) {
            await AlarmRefresh.run()
        }
    }

    /// Riprova ad aprire il database; aggiorna le sveglie prima dello stato.
    private func retry() {
        guard let opened = Self.openContainer() else { return }
        AlarmCenter.shared.container = opened
        container = opened
    }

    /// Un errore non deve mai eliminare o sostituire i file dei dati.
    private static func openContainer() -> ModelContainer? {
        try? ModelContainer(for: ShiftTemplate.self, ShiftEntry.self)
    }
}

/// Rinnovo periodico delle sveglie e degli avvisi beta quando l'app non viene aperta.
@MainActor
enum AlarmRefresh {
    nonisolated static let identifier = "app.turni.alarms"

    static func schedule() {
        guard AlarmCenter.shared.settings.isEnabled || BetaExpiry.current != nil else { return }
        let request = BGAppRefreshTaskRequest(identifier: identifier)
        request.earliestBeginDate = .now.addingTimeInterval(12 * 3600)
        try? BGTaskScheduler.shared.submit(request)
    }

    static func run() async {
        schedule()
        await BetaExpiry.refreshReminders()
        await AlarmCenter.shared.requestSync().value
    }
}
