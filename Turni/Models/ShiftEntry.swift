import Foundation
import SwiftData

/// Il turno assegnato a un giorno specifico.
@Model
final class ShiftEntry {
    /// Sempre all'inizio del giorno (Calendar.app).
    var date: Date
    var template: ShiftTemplate?
    var note: String
    /// Minuti di straordinario oltre al turno.
    var overtimeMinutes: Int = 0
    /// Sveglia solo per questo giorno: `nil` segue il turno, `alarmOff` la disattiva.
    var alarmOverride: Int?

    static let alarmOff = -1

    init(date: Date, template: ShiftTemplate? = nil, note: String = "", overtimeMinutes: Int = 0) {
        self.date = date.startOfDay
        self.template = template
        self.note = note
        self.overtimeMinutes = overtimeMinutes
    }

    var hasOvertime: Bool { overtimeMinutes > 0 }

    /// Ore del turno più straordinario.
    var totalWorkedMinutes: Int { (template?.workedMinutes ?? 0) + overtimeMinutes }

    var hasNote: Bool { !note.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }

    var isWorkShift: Bool { template.map { !$0.isDayOff } ?? false }

    /// Quando suona la sveglia di questo turno o giorno libero, se ne ha una.
    var alarmDate: Date? {
        guard let t = template, let minutes = alarmOverride ?? t.alarmMinutes,
              minutes != Self.alarmOff else { return nil }
        return AlarmPlanner.fireDate(day: date, alarmMinutes: minutes, startMinutes: t.alarmStartMinutes)
    }

    var startDate: Date? {
        guard let t = template, !t.isDayOff else { return nil }
        return Calendar.app.date(byAdding: .minute, value: t.startMinutes, to: date)
    }

    var endDate: Date? {
        guard let start = startDate, let t = template else { return nil }
        return Calendar.app.date(byAdding: .minute, value: t.durationMinutes, to: start)
    }
}
