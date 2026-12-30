import Foundation

/// Calcoli puri su quando far suonare le sveglie.
enum AlarmPlanner {
    static let horizonDays = 30
    /// Squilli di riserva delle sveglie con i calcoli: suonano anche se l'app è chiusa.
    static let backupCount = 8
    static let backupInterval: TimeInterval = 60
    /// Solo le prossime sveglie hanno le riserve: iOS limita il numero totale.
    static let wakesWithBackups = 2
    /// Dopo un'ora la sveglia smette comunque di ripetersi.
    static let expiry: TimeInterval = 3600

    /// Un orario successivo all'inizio del turno indica la sera prima (turno 00:30, sveglia 23:00).
    /// Senza inizio (giorni liberi) suona sempre nel giorno stesso.
    static func fireDate(day: Date, alarmMinutes: Int, startMinutes: Int?) -> Date? {
        let base = startMinutes.map { alarmMinutes > $0 } ?? false ? day.adding(days: -1) : day
        return Calendar.app.date(bySettingHour: alarmMinutes / 60, minute: alarmMinutes % 60, second: 0, of: base)
    }

    /// Minuti tra la sveglia e l'inizio del turno.
    static func lead(alarmMinutes: Int, startMinutes: Int) -> Int {
        wrap(startMinutes - alarmMinutes)
    }

    static func wrap(_ minutes: Int) -> Int {
        let day = ShiftMath.minutesPerDay
        return ((minutes % day) + day) % day
    }

    static func ringDates(from first: Date, backups: Int) -> [Date] {
        (0...max(0, backups)).map { first.addingTimeInterval(Double($0) * backupInterval) }
    }
}
