import Foundation

/// Festività nazionali italiane.
enum Holidays {
    /// Giorni fissi (mese, giorno).
    private static let fixed: [(Int, Int)] = [
        (1, 1),   // Capodanno
        (1, 6),   // Epifania
        (4, 25),  // Liberazione
        (5, 1),   // Festa dei lavoratori
        (6, 2),   // Festa della Repubblica
        (8, 15),  // Ferragosto
        (11, 1),  // Ognissanti
        (12, 8),  // Immacolata
        (12, 25), // Natale
        (12, 26), // Santo Stefano
    ]

    static func isHoliday(_ date: Date, calendar cal: Calendar = .app) -> Bool {
        let c = cal.dateComponents([.year, .month, .day], from: date)
        guard let y = c.year, let m = c.month, let d = c.day else { return false }
        if fixed.contains(where: { $0.0 == m && $0.1 == d }) { return true }
        // Lunedì dell'Angelo (Pasquetta).
        let easter = easterSunday(year: y)
        let monday = easter.day + 1
        let (em, ed) = monday > 31 && easter.month == 3 ? (4, monday - 31) : (easter.month, monday)
        return m == em && d == ed
    }

    /// Domenica di Pasqua (algoritmo gregoriano anonimo).
    static func easterSunday(year y: Int) -> (month: Int, day: Int) {
        let a = y % 19, b = y / 100, c = y % 100
        let d = b / 4, e = b % 4, f = (b + 8) / 25, g = (b - f + 1) / 3
        let h = (19 * a + b - d - g + 15) % 30
        let i = c / 4, k = c % 4
        let l = (32 + 2 * e + 2 * i - h - k) % 7
        let m = (a + 11 * h + 22 * l) / 451
        let month = (h + l - 7 * m + 114) / 31
        let day = (h + l - 7 * m + 114) % 31 + 1
        return (month, day)
    }
}
