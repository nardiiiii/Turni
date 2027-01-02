import Foundation
import SwiftData
import SwiftUI
import UniformTypeIdentifiers

/// Copia di tutti i dati di Turni in un file, per spostarli su un'altra installazione dell'app.
struct Backup: Codable, Equatable {
    struct Template: Codable, Equatable {
        var name: String
        var abbreviation: String
        var colorName: String
        var startMinutes: Int
        var endMinutes: Int
        var breakMinutes: Int
        var isDayOff: Bool
        var alarmMinutes: Int?
    }

    struct Day: Codable, Equatable {
        /// "2026-12-28": senza orario, così non dipende dal fuso.
        var date: String
        /// Posizione in `templates`.
        var template: Int?
        var note: String
        var overtimeMinutes: Int
        var alarmOverride: Int?
    }

    enum Failure: LocalizedError {
        case unreadable, newerVersion, damaged

        var errorDescription: String? {
            switch self {
            case .unreadable: "Questo file non è un backup di Turni."
            case .newerVersion: "Il backup viene da una versione più recente di Turni. Aggiorna l'app e riprova."
            case .damaged: "Il backup è danneggiato: i dati attuali non sono stati toccati."
            }
        }
    }

    static let currentVersion = 1
    static let statsOrderKey = "statsSectionOrder"

    var app = "Turni"
    var version = Backup.currentVersion
    var templates: [Template]
    var days: [Day]
    var alarm: AlarmSettings?
    var statsOrder: String?

    // MARK: File

    static func decode(_ data: Data) throws -> Backup {
        struct Header: Decodable { let app: String; let version: Int }
        guard let header = try? JSONDecoder().decode(Header.self, from: data), header.app == "Turni" else {
            throw Failure.unreadable
        }
        guard header.version <= currentVersion else { throw Failure.newerVersion }
        guard let backup = try? JSONDecoder().decode(Backup.self, from: data) else { throw Failure.damaged }
        return backup
    }

    func encoded() throws -> Data {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        return try encoder.encode(self)
    }

    // MARK: Database

    @MainActor
    static func make(from context: ModelContext) throws -> Backup {
        let templates = try context.fetch(FetchDescriptor<ShiftTemplate>(sortBy: [SortDescriptor(\.sortOrder)]))
        let entries = try context.fetch(FetchDescriptor<ShiftEntry>(sortBy: [SortDescriptor(\.date)]))
        let index = Dictionary(uniqueKeysWithValues: templates.enumerated().map { ($1.persistentModelID, $0) })
        return Backup(
            templates: templates.map {
                Template(name: $0.name, abbreviation: $0.abbreviation, colorName: $0.colorName,
                         startMinutes: $0.startMinutes, endMinutes: $0.endMinutes, breakMinutes: $0.breakMinutes,
                         isDayOff: $0.isDayOff, alarmMinutes: $0.alarmMinutes)
            },
            days: entries.map {
                Day(date: dayString($0.date), template: $0.template.flatMap { index[$0.persistentModelID] },
                    note: $0.note, overtimeMinutes: $0.overtimeMinutes, alarmOverride: $0.alarmOverride)
            })
    }

    /// Sostituisce tutti i dati presenti. Se qualcosa non va, quelli attuali restano com'erano.
    @MainActor
    func restore(in context: ModelContext) throws {
        // Controlla tutto prima di toccare il database.
        let dated = try days.map { day in
            guard let date = Self.date(from: day.date), day.template.map(templates.indices.contains) ?? true else {
                throw Failure.damaged
            }
            return (date, day)
        }
        try context.save()
        do {
            for entry in try context.fetch(FetchDescriptor<ShiftEntry>()) { context.delete(entry) }
            for template in try context.fetch(FetchDescriptor<ShiftTemplate>()) { context.delete(template) }
            let models = templates.enumerated().map { order, t in
                let model = ShiftTemplate(name: t.name, abbreviation: t.abbreviation, colorName: t.colorName,
                                          startMinutes: t.startMinutes, endMinutes: t.endMinutes,
                                          breakMinutes: t.breakMinutes, isDayOff: t.isDayOff, sortOrder: order)
                model.alarmMinutes = t.alarmMinutes
                context.insert(model)
                return model
            }
            for (date, day) in dated {
                let entry = ShiftEntry(date: date, template: day.template.map { models[$0] },
                                       note: day.note, overtimeMinutes: day.overtimeMinutes)
                entry.alarmOverride = day.alarmOverride
                context.insert(entry)
            }
            try context.save()
        } catch {
            context.rollback()
            throw error
        }
    }

    private static func dayString(_ date: Date) -> String {
        let c = Calendar.app.dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d", c.year ?? 0, c.month ?? 0, c.day ?? 0)
    }

    private static func date(from text: String) -> Date? {
        let parts = text.split(separator: "-").compactMap { Int($0) }
        guard parts.count == 3,
              let date = Calendar.app.date(from: DateComponents(year: parts[0], month: parts[1], day: parts[2])),
              dayString(date) == text else { return nil }
        return date
    }
}

/// Il file salvato da "Esporta dati".
nonisolated struct BackupDocument: FileDocument {
    static let readableContentTypes = [UTType.json]
    let data: Data

    init(data: Data) { self.data = data }

    init(configuration: ReadConfiguration) throws {
        data = configuration.file.regularFileContents ?? Data()
    }

    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper {
        FileWrapper(regularFileWithContents: data)
    }
}

/// Menu con esportazione e importazione dei dati, privacy e assistenza.
struct BackupMenu: View {
    @Environment(\.modelContext) private var context
    @AppStorage(Backup.statsOrderKey) private var statsOrder = ""

    @State private var document: BackupDocument?
    @State private var exporting = false
    @State private var importing = false
    @State private var candidate: Backup?
    @State private var confirming = false
    @State private var message = ""
    @State private var showsMessage = false

    var body: some View {
        Menu {
            Button("Esporta dati", systemImage: "square.and.arrow.up", action: export)
            Button("Importa dati", systemImage: "square.and.arrow.down") { importing = true }
            Divider()
            Link(destination: AppLinks.privacy) { Label("Privacy", systemImage: "hand.raised") }
            Link(destination: AppLinks.support) { Label("Assistenza", systemImage: "questionmark.circle") }
        } label: {
            Image(systemName: "ellipsis")
        }
        .accessibilityLabel("Dati, privacy e assistenza")
        .fileExporter(isPresented: $exporting, document: document, contentType: .json,
                      defaultFilename: "Turni backup") { result in
            switch result {
            case .success: show("Dati esportati. Per spostarli, apri l'altra app Turni e scegli Importa dati.")
            case .failure(let error): show(error.localizedDescription)
            }
        }
        .fileImporter(isPresented: $importing, allowedContentTypes: [.json]) { result in
            do { try read(result.get()) } catch { show(error.localizedDescription) }
        }
        .alert("Sostituire i dati?", isPresented: $confirming, presenting: candidate) { backup in
            Button("Sostituisci", role: .destructive) { restore(backup) }
            Button("Annulla", role: .cancel) {}
        } message: { backup in
            Text("Il backup contiene \(backup.days.count) giorni e \(backup.templates.count) tipi di turno. Prenderà il posto di tutto quello che c'è ora in questa app.")
        }
        .alert("Backup", isPresented: $showsMessage) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(message)
        }
    }

    private func export() {
        do {
            var backup = try Backup.make(from: context)
            backup.alarm = AlarmCenter.shared.settings
            backup.statsOrder = statsOrder
            document = BackupDocument(data: try backup.encoded())
            exporting = true
        } catch {
            show(error.localizedDescription)
        }
    }

    private func read(_ url: URL) throws {
        let scoped = url.startAccessingSecurityScopedResource()
        defer { if scoped { url.stopAccessingSecurityScopedResource() } }
        candidate = try Backup.decode(Data(contentsOf: url))
        confirming = true
    }

    private func restore(_ backup: Backup) {
        do {
            try backup.restore(in: context)
        } catch {
            return show(error.localizedDescription)
        }
        if let order = backup.statsOrder { statsOrder = order }
        if let alarm = backup.alarm { AlarmCenter.shared.settings = alarm }
        Task {
            // Su un'app appena installata il permesso va chiesto di nuovo.
            let center = AlarmCenter.shared
            let allowed = center.settings.isEnabled ? await center.requestAuthorization() : true
            await center.requestSync().value
            show("Importati \(backup.days.count) giorni e \(backup.templates.count) tipi di turno."
                 + (allowed ? "" : " Le sveglie non suoneranno finché non dai il permesso nella scheda Sveglia."))
        }
    }

    private func show(_ text: String) {
        message = text
        showsMessage = true
    }
}
