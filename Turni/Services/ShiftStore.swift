import Foundation
import SwiftData

/// Operazioni di scrittura sui turni.
@MainActor
enum ShiftStore {
    static func entry(for day: Date, in context: ModelContext) -> ShiftEntry? {
        let d = day.startOfDay
        var descriptor = FetchDescriptor<ShiftEntry>(predicate: #Predicate { $0.date == d })
        descriptor.fetchLimit = 1
        return try? context.fetch(descriptor).first
    }

    static func entries(from start: Date, through end: Date, in context: ModelContext) -> [Date: ShiftEntry] {
        let s = start.startOfDay, e = end.startOfDay
        let descriptor = FetchDescriptor<ShiftEntry>(predicate: #Predicate { $0.date >= s && $0.date <= e })
        let list = (try? context.fetch(descriptor)) ?? []
        return Dictionary(list.map { ($0.date, $0) }, uniquingKeysWith: { a, _ in a })
    }

    /// Imposta turno, nota e straordinario di un giorno; elimina la voce se resta vuota.
    static func set(_ template: ShiftTemplate?, note: String, overtimeMinutes: Int = 0,
                    for day: Date, in context: ModelContext) {
        apply(template, note: note, overtimeMinutes: overtimeMinutes, for: day,
              existing: entry(for: day, in: context), in: context)
    }

    /// Assegna solo il turno, mantenendo nota e straordinario.
    /// Passa `existing` quando la voce è già nota per evitare una lettura dal database.
    static func assign(_ template: ShiftTemplate?, to day: Date, overwrite: Bool = true,
                       existing: ShiftEntry?? = nil, in context: ModelContext) {
        let current = existing ?? entry(for: day, in: context)
        if !overwrite, current?.template != nil { return }
        apply(template, note: current?.note ?? "", overtimeMinutes: current?.overtimeMinutes ?? 0,
              for: day, existing: current, in: context)
    }

    /// Come `set`, ma con la voce del giorno già nota (per importazioni in blocco).
    static func upsert(_ template: ShiftTemplate?, note: String, overtimeMinutes: Int,
                       for day: Date, existing: ShiftEntry?, in context: ModelContext) {
        apply(template, note: note, overtimeMinutes: overtimeMinutes, for: day, existing: existing, in: context)
    }

    private static func apply(_ template: ShiftTemplate?, note: String, overtimeMinutes: Int,
                              for day: Date, existing: ShiftEntry?, in context: ModelContext) {
        let trimmed = note.trimmingCharacters(in: .whitespacesAndNewlines)
        let overtime = max(0, overtimeMinutes)
        let isEmpty = template == nil && trimmed.isEmpty && overtime == 0
        if let existing {
            if isEmpty {
                context.delete(existing)
            } else {
                if existing.template != template {
                    existing.template = template
                    existing.alarmOverride = nil  // l'eccezione valeva per il turno di prima
                }
                if existing.note != trimmed { existing.note = trimmed }
                if existing.overtimeMinutes != overtime { existing.overtimeMinutes = overtime }
            }
        } else if !isEmpty {
            context.insert(ShiftEntry(date: day, template: template, note: trimmed, overtimeMinutes: overtime))
        }
    }

    /// Applica una sequenza ciclica di turni a un intervallo di giorni. Restituisce i giorni modificati.
    @discardableResult
    static func applyRotation(_ pattern: [ShiftTemplate], from start: Date, through end: Date,
                              overwrite: Bool, in context: ModelContext) -> Int {
        guard !pattern.isEmpty, start <= end else { return 0 }
        let existing = entries(from: start, through: end, in: context)  // una sola lettura
        var day = start.startOfDay
        let last = end.startOfDay
        var index = 0
        var changed = 0
        while day <= last {
            let current = existing[day]
            if overwrite || current?.template == nil {
                assign(pattern[index % pattern.count], to: day, existing: .some(current), in: context)
                changed += 1
            }
            index += 1
            day = day.adding(days: 1)
        }
        try? context.save()
        return changed
    }

    static func seedDefaultsIfNeeded(in context: ModelContext) {
        let count = (try? context.fetchCount(FetchDescriptor<ShiftTemplate>())) ?? 0
        guard count == 0 else { return }
        let defaults = [
            ShiftTemplate(name: "Mattina", abbreviation: "M", colorName: "orange",
                          startMinutes: 6 * 60, endMinutes: 14 * 60, sortOrder: 0),
            ShiftTemplate(name: "Pomeriggio", abbreviation: "P", colorName: "blue",
                          startMinutes: 14 * 60, endMinutes: 22 * 60, sortOrder: 1),
            ShiftTemplate(name: "Notte", abbreviation: "N", colorName: "indigo",
                          startMinutes: 22 * 60, endMinutes: 6 * 60, sortOrder: 2),
            ShiftTemplate(name: "Riposo", abbreviation: "R", colorName: "green",
                          isDayOff: true, sortOrder: 3),
            vacation(sortOrder: 4),
        ]
        defaults.forEach(context.insert)
    }

    /// Aggiunge "Ferie" a chi usava l'app prima che fosse tra i tipi predefiniti.
    static func addVacationIfMissing(in context: ModelContext) {
        guard let all = try? context.fetch(FetchDescriptor<ShiftTemplate>()),
              !all.contains(where: { $0.name.localizedCaseInsensitiveContains("ferie") }) else { return }
        context.insert(vacation(sortOrder: (all.map(\.sortOrder).max() ?? -1) + 1))
    }

    private static func vacation(sortOrder: Int) -> ShiftTemplate {
        ShiftTemplate(name: "Ferie", abbreviation: "F", colorName: "pink", isDayOff: true, sortOrder: sortOrder)
    }
}
