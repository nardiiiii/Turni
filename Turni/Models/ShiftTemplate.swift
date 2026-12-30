import SwiftData
import SwiftUI

/// Un tipo di turno riutilizzabile (es. "Mattina 06–14").
@Model
final class ShiftTemplate {
    var name: String
    var abbreviation: String
    var colorName: String
    var startMinutes: Int
    var endMinutes: Int
    var breakMinutes: Int
    var isDayOff: Bool
    var sortOrder: Int
    /// Orario della sveglia in minuti dalla mezzanotte; `nil` se il turno non ne ha una.
    var alarmMinutes: Int?

    @Relationship(deleteRule: .nullify, inverse: \ShiftEntry.template)
    var entries: [ShiftEntry]? = []

    init(name: String, abbreviation: String, colorName: String,
         startMinutes: Int = 8 * 60, endMinutes: Int = 16 * 60,
         breakMinutes: Int = 0, isDayOff: Bool = false, sortOrder: Int = 0) {
        self.name = name
        self.abbreviation = abbreviation
        self.colorName = colorName
        self.startMinutes = startMinutes
        self.endMinutes = endMinutes
        self.breakMinutes = breakMinutes
        self.isDayOff = isDayOff
        self.sortOrder = sortOrder
    }

    var color: Color { ShiftPalette.color(colorName) }

    /// Colore del testo sopra il colore pieno (scuro sui colori chiari).
    var onColor: Color { ShiftPalette.onColor(colorName) }

    var durationMinutes: Int {
        isDayOff ? 0 : ShiftMath.duration(start: startMinutes, end: endMinutes)
    }

    var workedMinutes: Int {
        isDayOff ? 0 : ShiftMath.worked(start: startMinutes, end: endMinutes, breakMinutes: breakMinutes)
    }

    var nightMinutes: Int {
        isDayOff ? 0 : ShiftMath.nightMinutes(start: startMinutes, end: endMinutes)
    }

    var isOvernight: Bool {
        !isDayOff && startMinutes + durationMinutes > ShiftMath.minutesPerDay
    }

    /// Inizio a cui si riferisce la sveglia; `nil` nei giorni liberi, che non hanno un orario.
    var alarmStartMinutes: Int? { isDayOff ? nil : startMinutes }

    /// Orario proposto quando si attiva la sveglia: un'ora prima del turno, alle 09:00 nei giorni liberi.
    var defaultAlarmMinutes: Int {
        isDayOff ? 9 * 60 : AlarmPlanner.wrap(startMinutes - 60)
    }

    /// "06:00 – 14:00" oppure "Riposo"
    var timeRange: String {
        isDayOff ? "Giorno libero" : "\(ShiftMath.clock(startMinutes)) – \(ShiftMath.clock(endMinutes))"
    }

    var shortLabel: String {
        abbreviation.isEmpty ? String(name.prefix(1)).uppercased() : abbreviation
    }
}
