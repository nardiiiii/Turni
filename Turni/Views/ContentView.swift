import SwiftData
import SwiftUI

struct ContentView: View {
    @Environment(\.modelContext) private var context
    @Environment(\.scenePhase) private var scenePhase
    @AppStorage("didSeedDefaults") private var didSeed = false
    @AppStorage("didAddVacation") private var didAddVacation = false
    @State private var tab: AppTab = .today
    /// Aumenta quando si tocca di nuovo la scheda già aperta.
    @State private var calendarReselect = 0
    @State private var statsReselect = 0

    /// Riconosce il secondo tocco sulla scheda attiva (riporta al mese in corso).
    private var tabSelection: Binding<AppTab> {
        Binding {
            tab
        } set: { new in
            if new == tab {
                switch new {
                case .calendar: calendarReselect += 1
                case .stats: statsReselect += 1
                default: break
                }
            }
            tab = new
        }
    }

    var body: some View {
        TabView(selection: tabSelection) {
            Tab("Oggi", systemImage: "sun.max.fill", value: .today) {
                TodayView(openCalendar: { tab = .calendar })
            }
            Tab("Calendario", systemImage: "calendar", value: .calendar) {
                CalendarView(reselect: calendarReselect)
            }
            Tab("Riepilogo", systemImage: "chart.bar.fill", value: .stats) {
                StatsView(reselect: statsReselect)
            }
            Tab("Sveglia", systemImage: "alarm.fill", value: .alarm) {
                AlarmView()
            }
            Tab("Turni", systemImage: "clock.fill", value: .templates) {
                TemplatesView()
            }
        }
        // La barra si riduce scorrendo e lascia spazio al contenuto.
        .tabBarMinimizeBehavior(.onScrollDown)
        // Niente barra di scorrimento laterale in tutta l'app.
        .scrollIndicators(.hidden)
        // Le sveglie seguono ogni modifica salvata ai turni.
        .onReceive(NotificationCenter.default.publisher(for: ModelContext.didSave)) { _ in
            AlarmCenter.shared.requestSync()
        }
        .onChange(of: scenePhase, initial: true) { _, phase in
            switch phase {
            case .active:
                AlarmCenter.shared.refreshPending()
                AlarmCenter.shared.requestSync()
            case .background:
                try? context.save()
                BackgroundWork.run { await AlarmCenter.shared.requestSync().value }
                AlarmRefresh.schedule()
            default: break
            }
        }
        .onChange(of: AlarmCenter.shared.pending?.key, initial: true) {
            ChallengeWindow.update(for: AlarmCenter.shared.pending)
        }
        .task { await AlarmCenter.shared.observe() }
        .task {
            #if DEBUG
            let args = ProcessInfo.processInfo.arguments
            if let i = args.firstIndex(of: "-tab"), i + 1 < args.count {
                tab = ["calendar": .calendar, "stats": .stats, "alarm": .alarm, "templates": .templates][args[i + 1]] ?? .today
            }
            #endif
            if !didAddVacation {
                // Una volta sola: se poi la elimini non torna.
                if didSeed { ShiftStore.addVacationIfMissing(in: context) }
                didAddVacation = true
            }
            guard !didSeed else { return }
            ShiftStore.seedDefaultsIfNeeded(in: context)
            didSeed = true
            #if DEBUG
            if ProcessInfo.processInfo.arguments.contains("-demo") {
                try? context.save()
                let ts = (try? context.fetch(FetchDescriptor<ShiftTemplate>(sortBy: [SortDescriptor(\.sortOrder)]))) ?? []
                if ts.count >= 4 {
                    let pattern = [ts[0], ts[0], ts[1], ts[1], ts[2], ts[2], ts[3], ts[3]]
                    let start = Date.now.monthInterval.start
                    ShiftStore.applyRotation(pattern, from: start, through: start.adding(months: 2), overwrite: true, in: context)
                    for (offset, minutes) in [(2, 90), (9, 45), (16, 120)] {
                        ShiftStore.entry(for: start.adding(days: offset), in: context)?.overtimeMinutes = minutes
                    }
                }
            }
            #endif
        }
    }
}

enum AppTab: Hashable {
    case today, calendar, stats, alarm, templates
}

#Preview {
    ContentView()
        .modelContainer(for: [ShiftTemplate.self, ShiftEntry.self], inMemory: true)
}
