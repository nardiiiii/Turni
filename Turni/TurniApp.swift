import BackgroundTasks
import SwiftData
import SwiftUI

@main
struct TurniApp: App {
    private let container: ModelContainer

    init() {
        do {
            container = try ModelContainer(for: ShiftTemplate.self, ShiftEntry.self)
        } catch {
            fatalError("Impossibile aprire i dati: \(error)")
        }
        // Disponibile anche quando iOS avvia l'app in background per una sveglia.
        AlarmCenter.shared.container = container
    }

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environment(\.locale, .it)
                .environment(\.calendar, .app)
        }
        .modelContainer(container)
        .backgroundTask(.appRefresh(AlarmRefresh.identifier)) {
            await AlarmRefresh.run()
        }
    }
}

/// Rinnovo periodico delle sveglie quando l'app non viene aperta.
@MainActor
enum AlarmRefresh {
    nonisolated static let identifier = "app.turni.alarms"

    static func schedule() {
        guard AlarmCenter.shared.settings.isEnabled else { return }
        let request = BGAppRefreshTaskRequest(identifier: identifier)
        request.earliestBeginDate = .now.addingTimeInterval(12 * 3600)
        try? BGTaskScheduler.shared.submit(request)
    }

    static func run() async {
        schedule()
        await AlarmCenter.shared.requestSync().value
    }
}
