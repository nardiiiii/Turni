import Foundation

extension Locale {
    static let it = Locale(identifier: "it_IT")
}

extension Calendar {
    /// Calendario dell'app: gregoriano, italiano, settimana che inizia di lunedì.
    static let app: Calendar = {
        var c = Calendar(identifier: .gregorian)
        c.locale = .it
        c.firstWeekday = 2
        c.timeZone = .current
        return c
    }()
}

extension Date {
    var startOfDay: Date { Calendar.app.startOfDay(for: self) }

    func adding(days: Int) -> Date {
        Calendar.app.date(byAdding: .day, value: days, to: self) ?? self
    }

    func adding(months: Int) -> Date {
        Calendar.app.date(byAdding: .month, value: months, to: self) ?? self
    }

    var monthInterval: DateInterval {
        Calendar.app.dateInterval(of: .month, for: self) ?? DateInterval(start: self, duration: 0)
    }

    var weekInterval: DateInterval {
        Calendar.app.dateInterval(of: .weekOfYear, for: self) ?? DateInterval(start: self, duration: 0)
    }

    var isToday: Bool { Calendar.app.isDateInToday(self) }

    var isWeekend: Bool { Calendar.app.isDateInWeekend(self) }

    /// "dicembre 2026"
    var monthTitle: String {
        formatted(.dateTime.month(.wide).year().locale(.it))
    }

    /// "giovedì 11 dicembre"
    var longDay: String {
        formatted(.dateTime.weekday(.wide).day().month(.wide).locale(.it))
    }
}
