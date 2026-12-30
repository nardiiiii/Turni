import ActivityKit
import AlarmKit
import Foundation
import Observation
import SwiftData
import SwiftUI

nonisolated struct ShiftAlarmMetadata: AlarmMetadata {}

/// Una sveglia programmata, con tutti i suoi squilli (principale e riserve).
struct Wake: Codable, Equatable, Identifiable {
    let key: String
    let title: String
    let colorName: String
    var fireDate: Date
    let challenge: Bool
    let snooze: Bool
    let backups: Int
    var ringIDs: [UUID] = []
    var isSnoozed = false

    static let testKey = "test"

    var id: String { key }
    var isTest: Bool { key == Self.testKey }

    /// Cambia quando la sveglia va riprogrammata.
    var signature: String { "\(key)|\(title)|\(colorName)|\(challenge)|\(snooze)|\(backups)" }

    func hasFired(at now: Date) -> Bool { fireDate <= now.addingTimeInterval(1) }
    func isExpired(at now: Date) -> Bool { now >= fireDate.addingTimeInterval(AlarmPlanner.expiry) }
    /// Già suonata, posticipata o di prova: la sincronizzazione non la tocca.
    func isActive(at now: Date) -> Bool { isTest || isSnoozed || hasFired(at: now) }
}

/// Tiene le sveglie di iOS allineate ai turni e gestisce posticipo e calcoli.
@MainActor @Observable
final class AlarmCenter {
    static let shared = AlarmCenter()

    var settings = AlarmSettings.load() {
        didSet {
            guard settings != oldValue else { return }
            settings.save()
            requestSync()
        }
    }
    private(set) var wakes: [Wake] = [] {
        didSet {
            if let data = try? JSONEncoder().encode(wakes) {
                UserDefaults.standard.set(data, forKey: Self.wakesKey)
            }
        }
    }
    private(set) var authorization = AlarmManager.shared.authorizationState
    private(set) var errorMessage: String?
    /// Sveglia suonata con i calcoli ancora da risolvere.
    private(set) var pending: Wake?

    @ObservationIgnored var container: ModelContainer?
    @ObservationIgnored private var syncTask: Task<Void, Never>?
    @ObservationIgnored private var needsSync = false
    /// Squilli in corso di programmazione, non ancora registrati in `wakes`.
    @ObservationIgnored private var inFlight: Set<UUID> = []
    @ObservationIgnored private var isObserving = false

    private static let wakesKey = "alarmWakes"
    private var manager: AlarmManager { .shared }

    private init() {
        if let data = UserDefaults.standard.data(forKey: Self.wakesKey),
           let saved = try? JSONDecoder().decode([Wake].self, from: data) {
            wakes = saved
        }
    }

    /// Prossima sveglia che suonerà.
    var next: Wake? { upcoming.first }

    var upcoming: [Wake] {
        let now = Date.now
        return wakes.filter { !$0.isTest && $0.fireDate > now }.sorted { $0.fireDate < $1.fireDate }
    }

    // MARK: Permesso

    @discardableResult
    func requestAuthorization() async -> Bool {
        if manager.authorizationState == .notDetermined {
            _ = try? await AlarmManager.shared.requestAuthorization()
        }
        authorization = manager.authorizationState
        return authorization == .authorized
    }

    /// Segue le sveglie di sistema: serve quando una suona con l'app aperta.
    func observe() async {
        guard !isObserving else { return }
        isObserving = true
        defer { isObserving = false }
        for await _ in AlarmManager.shared.alarmUpdates {
            refreshPending()
        }
    }

    // MARK: Sincronizzazione

    @discardableResult
    func requestSync() -> Task<Void, Never> {
        needsSync = true
        if let syncTask { return syncTask }
        let task = Task {
            while needsSync {
                needsSync = false
                await performSync()
            }
            syncTask = nil
        }
        syncTask = task
        return task
    }

    private func performSync() async {
        authorization = manager.authorizationState
        errorMessage = nil
        let now = Date.now

        for wake in wakes where wake.isExpired(at: now) { remove(wake.key) }
        if !settings.isEnabled {
            for wake in wakes where wake.isSnoozed && !wake.hasFired(at: now) && !wake.isTest { remove(wake.key) }
        }

        guard let desired = plan(now: now) else {
            errorMessage = "Non riesco a leggere i turni: le sveglie già programmate restano invariate."
            return
        }
        let wanted = Set(desired.map(\.key))
        for wake in wakes where !wake.isActive(at: now) && !wanted.contains(wake.key) { remove(wake.key) }

        let live = (try? manager.alarms).map { Set($0.map(\.id)) }
        scheduling: for wake in desired {
            let current = wakes.first { $0.key == wake.key }
            if let current {
                if current.isActive(at: .now) { continue }
                let isLive = live.map { ids in current.ringIDs.allSatisfy(ids.contains) } ?? true
                if current.signature == wake.signature, isLive { continue }
            }
            while true {
                do {
                    var installed = wake
                    installed.ringIDs = try await schedule(
                        wake, at: AlarmPlanner.ringDates(from: wake.fireDate, backups: wake.backups))
                    let old = wakes.first { $0.key == wake.key }?.ringIDs ?? []
                    wakes.removeAll { $0.key == wake.key }
                    wakes.append(installed)
                    inFlight.subtract(installed.ringIDs)
                    cancel(old)
                    break
                } catch AlarmManager.AlarmError.maximumLimitReached {
                    // Spazio finito: le sveglie vicine hanno la precedenza su quelle lontane.
                    let farthest = wakes
                        .filter { !$0.isActive(at: .now) && $0.fireDate > wake.fireDate }
                        .max { $0.fireDate < $1.fireDate }
                    guard let farthest else {
                        if wakes.filter({ !$0.isTest }).isEmpty {
                            errorMessage = "iOS non accetta altre sveglie in questo momento."
                        }
                        break scheduling
                    }
                    remove(farthest.key)
                } catch {
                    errorMessage = "Non riesco a programmare le sveglie: \(error.localizedDescription)"
                    break scheduling
                }
            }
        }

        // Elimina gli squilli rimasti senza una sveglia corrispondente.
        let known = Set(wakes.flatMap(\.ringIDs)).union(inFlight)
        let orphans = ((try? manager.alarms) ?? []).filter { $0.state == .scheduled && !known.contains($0.id) }
        cancel(orphans.map(\.id))
        refreshPending()
    }

    /// Le sveglie da avere, in ordine di data. `nil` se i turni non sono leggibili.
    private func plan(now: Date) -> [Wake]? {
        guard settings.isEnabled, authorization == .authorized else { return [] }
        guard let container else { return nil }
        let start = now.startOfDay, end = start.adding(days: AlarmPlanner.horizonDays)
        let descriptor = FetchDescriptor<ShiftEntry>(predicate: #Predicate { $0.date >= start && $0.date <= end })
        guard let entries = try? container.mainContext.fetch(descriptor) else { return nil }

        let dated = entries
            .compactMap { entry in entry.alarmDate.map { (date: $0, entry: entry) } }
            .filter { $0.date > now.addingTimeInterval(2) }
            .sorted { $0.date < $1.date }
        var seen = Set<Date>()
        return dated.filter { seen.insert($0.date).inserted }.enumerated().compactMap { index, item in
            guard let template = item.entry.template else { return nil }
            let backups = settings.challengeEnabled && index < AlarmPlanner.wakesWithBackups
                ? AlarmPlanner.backupCount : 0
            return Wake(key: String(Int(item.date.timeIntervalSince1970)),
                        title: template.isDayOff ? template.name
                            : "\(template.name) · inizio \(ShiftMath.clock(template.startMinutes))",
                        colorName: template.colorName, fireDate: item.date,
                        challenge: settings.challengeEnabled, snooze: settings.snoozeEnabled, backups: backups)
        }
    }

    // MARK: Azioni

    /// Sveglia di prova, identica a quelle vere.
    func scheduleTest(after seconds: TimeInterval = 10) async {
        guard await requestAuthorization() else { return }
        remove(Wake.testKey)
        let wake = Wake(key: Wake.testKey, title: "Sveglia di prova", colorName: "orange",
                        fireDate: .now.addingTimeInterval(seconds), challenge: settings.challengeEnabled,
                        snooze: settings.snoozeEnabled,
                        backups: settings.challengeEnabled ? AlarmPlanner.backupCount : 0)
        wakes.append(wake)
        await replaceRings(key: wake.key, with: AlarmPlanner.ringDates(from: wake.fireDate, backups: wake.backups))
    }

    func snooze(key: String) async {
        guard let i = wakes.firstIndex(where: { $0.key == key }) else { return }
        let date = Date.now.addingTimeInterval(Double(settings.snoozeMinutes) * 60)
        wakes[i].fireDate = date
        wakes[i].isSnoozed = true
        Siren.shared.stop()
        let backups = wakes[i].challenge ? AlarmPlanner.backupCount : 0
        refreshPending()
        await replaceRings(key: key, with: AlarmPlanner.ringDates(from: date, backups: backups))
    }

    /// Fa ripartire la sveglia tra poco, mantenendo le riserve successive.
    func ringAgain(key: String, after seconds: TimeInterval, backups: Int = AlarmPlanner.backupCount) async {
        let now = Date.now
        guard let wake = wakes.first(where: { $0.key == key }), wake.challenge, !wake.isExpired(at: now) else { return }
        await replaceRings(key: key, with: AlarmPlanner.ringDates(from: now.addingTimeInterval(seconds),
                                                                  backups: backups))
    }

    /// Ultimo squillo prima che l'app venga chiusa. Blocca per poco: dopo, il processo non esiste più.
    func ringBeforeExit(_ wake: Wake) {
        let id = UUID()
        if let i = wakes.firstIndex(where: { $0.key == wake.key }) { wakes[i].ringIDs.append(id) }
        let done = DispatchSemaphore(value: 0)
        Task.detached {
            try? await Self.install(wake, id: id, at: .now.addingTimeInterval(2))
            done.signal()
        }
        _ = done.wait(timeout: .now() + 3)
    }

    func solved(key: String) {
        Siren.shared.stop()
        remove(key)
        refreshPending()
        requestSync()
    }

    func refreshPending() {
        let now = Date.now
        let current = wakes.first { $0.challenge && $0.hasFired(at: now) && !$0.isExpired(at: now) }
        if current?.key != pending?.key { pending = current }
    }

    // MARK: AlarmKit

    /// Programma prima i nuovi squilli e solo dopo toglie i vecchi: non resta mai scoperta.
    private func replaceRings(key: String, with dates: [Date]) async {
        guard let wake = wakes.first(where: { $0.key == key }) else { return }
        do {
            let ids = try await schedule(wake, at: dates)
            defer { inFlight.subtract(ids) }
            // Nel frattempo i calcoli potrebbero essere stati risolti.
            guard let i = wakes.firstIndex(where: { $0.key == key }) else { return cancel(ids) }
            let old = wakes[i].ringIDs
            wakes[i].ringIDs = ids
            cancel(old)
        } catch {
            errorMessage = "Non riesco a programmare la sveglia: \(error.localizedDescription)"
        }
    }

    /// Gli ID restituiti restano in `inFlight` finché chi chiama non li registra.
    private func schedule(_ wake: Wake, at dates: [Date]) async throws -> [UUID] {
        let ids = dates.map { _ in UUID() }
        inFlight.formUnion(ids)
        do {
            for (id, date) in zip(ids, dates) {
                try await Self.install(wake, id: id, at: date)
            }
            return ids
        } catch {
            cancel(ids)
            inFlight.subtract(ids)
            throw error
        }
    }

    private nonisolated static func install(_ wake: Wake, id: UUID, at date: Date) async throws {
        _ = try await AlarmManager.shared.schedule(id: id, configuration: configuration(for: wake, at: date))
    }

    private nonisolated static func configuration(for wake: Wake, at date: Date) -> AlarmManager.AlarmConfiguration<ShiftAlarmMetadata> {
        let secondary: AlarmButton? = if wake.challenge {
            AlarmButton(text: "Risolvi", textColor: .white, systemImageName: "function")
        } else if wake.snooze {
            AlarmButton(text: "Posticipa", textColor: .white, systemImageName: "zzz")
        } else {
            nil
        }
        let title: LocalizedStringResource = "\(wake.title)"
        let alert: AlarmPresentation.Alert
        if #available(iOS 26.1, *) {
            alert = .init(title: title, secondaryButton: secondary,
                          secondaryButtonBehavior: secondary == nil ? nil : .custom)
        } else {
            alert = .init(title: title,
                          stopButton: AlarmButton(text: "Stop", textColor: .white, systemImageName: "stop.fill"),
                          secondaryButton: secondary, secondaryButtonBehavior: secondary == nil ? nil : .custom)
        }
        let attributes = AlarmAttributes<ShiftAlarmMetadata>(
            presentation: AlarmPresentation(alert: alert), tintColor: ShiftPalette.color(wake.colorName))
        if wake.challenge {
            return .alarm(schedule: .fixed(date), attributes: attributes,
                          stopIntent: RingAgainIntent(key: wake.key), secondaryIntent: SolveAlarmIntent(key: wake.key))
        }
        return .alarm(schedule: .fixed(date), attributes: attributes,
                      secondaryIntent: wake.snooze ? SnoozeAlarmIntent(key: wake.key) : nil)
    }

    private func remove(_ key: String) {
        let ids = wakes.filter { $0.key == key }.flatMap(\.ringIDs)
        wakes.removeAll { $0.key == key }
        cancel(ids)
    }

    private func cancel(_ ids: [UUID]) {
        for id in ids {
            try? manager.stop(id: id)
            try? manager.cancel(id: id)
        }
    }
}
