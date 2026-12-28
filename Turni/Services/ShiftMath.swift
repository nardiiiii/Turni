import Foundation

/// Calcoli puri sugli orari dei turni (minuti dalla mezzanotte).
enum ShiftMath {
    static let minutesPerDay = 24 * 60

    /// Durata di un turno; gestisce i turni a cavallo della mezzanotte.
    /// Inizio e fine uguali significano un turno di 24 ore.
    static func duration(start: Int, end: Int) -> Int {
        let d = (end - start + minutesPerDay) % minutesPerDay
        return d == 0 ? minutesPerDay : d
    }

    /// Minuti effettivamente lavorati (durata meno pausa).
    static func worked(start: Int, end: Int, breakMinutes: Int) -> Int {
        max(0, duration(start: start, end: end) - breakMinutes)
    }

    /// Minuti del turno che cadono nella fascia notturna (default 22:00–06:00).
    static func nightMinutes(start: Int, end: Int, nightStart: Int = 22 * 60, nightEnd: Int = 6 * 60) -> Int {
        let s = start
        let e = start + duration(start: start, end: end)
        var total = 0
        for k in -1...1 {
            let ws = nightStart + k * minutesPerDay
            let we = nightEnd + (k + 1) * minutesPerDay
            total += max(0, min(e, we) - max(s, ws))
        }
        return total
    }

    /// "06:00"
    static func clock(_ minutes: Int) -> String {
        let m = ((minutes % minutesPerDay) + minutesPerDay) % minutesPerDay
        return String(format: "%02d:%02d", m / 60, m % 60)
    }

    /// "7 h 30 min", "8 h", "45 min"
    static func durationText(_ minutes: Int) -> String {
        let h = minutes / 60, m = minutes % 60
        switch (h, m) {
        case (0, 0): return "0 h"
        case (0, _): return "\(m) min"
        case (_, 0): return "\(h) h"
        default: return "\(h) h \(m) min"
        }
    }

    /// "+1 h 30 min"
    static func overtimeText(_ minutes: Int) -> String {
        "+" + durationText(minutes)
    }

    /// Forma breve per il calendario: "+2 H", "+2,5 H" (mezz'ora), "+2,15 H" / "+2,45 H" (minuti).
    static func compactOvertime(_ minutes: Int) -> String {
        let h = minutes / 60, m = minutes % 60
        switch m {
        case 0: return "+\(h) H"
        case 30: return "+\(h),5 H"
        default: return "+\(h),\(String(format: "%02d", m)) H"
        }
    }

    /// "32,5" — ore in formato compatto per le statistiche.
    static func hoursText(_ minutes: Int) -> String {
        let hours = Double(minutes) / 60
        return hours.formatted(.number.precision(.fractionLength(0...1)).locale(.it))
    }
}
