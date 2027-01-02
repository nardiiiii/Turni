import Foundation
import UserNotifications

/// Scadenza della build TestFlight: 90 giorni dopo la data di creazione.
struct BetaExpiry: Equatable, Sendable {
    static let lifetimeDays = 90
    static let warningDays = 14
    static let reminderDays = [14, 7, 2]

    /// Nil nelle build non TestFlight: lì la data è vuota.
    static let current = BetaExpiry(buildDate: Bundle.main.object(forInfoDictionaryKey: "TurniBetaBuildDate") as? String)

    let expiry: Date

    /// Calendario UTC per la data di creazione.
    private static let utc: Calendar = {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = .gmt
        return c
    }()

    /// Formato stretto "yyyy-MM-dd": 2027-02-30 e 2027-1-2 vengono scartati.
    init?(buildDate: String?) {
        guard let buildDate, buildDate.count == 10 else { return nil }
        for (i, c) in buildDate.enumerated() {
            let isSeparator = i == 4 || i == 7
            guard isSeparator ? c == "-" : (c.isASCII && c.isNumber) else { return nil }
        }
        guard let year = Int(buildDate.prefix(4)),
              let month = Int(buildDate.dropFirst(5).prefix(2)),
              let day = Int(buildDate.suffix(2)),
              let start = Self.utc.date(from: DateComponents(year: year, month: month, day: day))
        else { return nil }
        // Andata e ritorno: se il calendario ha spostato la data, non è valida.
        let back = Self.utc.dateComponents([.year, .month, .day], from: start)
        guard back.year == year, back.month == month, back.day == day else { return nil }
        // Mezzanotte UTC precede sempre il caricamento, così la data non è mai in ritardo.
        expiry = Self.utc.date(byAdding: .day, value: Self.lifetimeDays, to: start) ?? start
    }

    /// Giorni che mancano alla scadenza, contati sul calendario dell'app.
    func daysLeft(at now: Date) -> Int {
        Calendar.app.dateComponents([.day], from: now.startOfDay, to: expiry.startOfDay).day ?? 0
    }

    /// Dentro la finestra dell'avviso nella scheda Oggi.
    func isExpiring(at now: Date) -> Bool {
        daysLeft(at: now) <= Self.warningDays
    }

    struct Reminder: Equatable, Sendable {
        let daysBefore: Int
        let date: Date
    }

    /// Avvisi ancora da programmare: alle 18:00, nei giorni indicati prima della scadenza.
    func reminders(after now: Date) -> [Reminder] {
        Self.reminderDays.compactMap { days in
            let day = expiry.startOfDay.adding(days: -days)
            guard let date = Calendar.app.date(bySettingHour: 18, minute: 0, second: 0, of: day),
                  date > now
            else { return nil }
            return Reminder(daysBefore: days, date: date)
        }
    }

    /// "2 aprile"
    var dayText: String {
        expiry.formatted(.dateTime.day().month(.wide).locale(.it))
    }
}

extension BetaExpiry {
    /// Riprogramma gli avvisi: quelli della versione precedente spariscono.
    @MainActor
    static func refreshReminders() async {
        let now = Date.now
        let center = UNUserNotificationCenter.current()
        let ids = reminderDays.map { "beta-\($0)" }
        center.removePendingNotificationRequests(withIdentifiers: ids)
        if current?.isExpiring(at: now) != true { center.removeDeliveredNotifications(withIdentifiers: ids) }
        // Si programmano subito, anche a mesi dalla scadenza: chi non apre più l'app li riceve comunque.
        guard let current, await isAllowed() else { return }
        for reminder in current.reminders(after: now) {
            let content = UNMutableNotificationContent()
            content.title = "Turni sta per scadere"
            content.body = "Turni scade il \(current.dayText). Apri TestFlight e aggiorna, altrimenti la sveglia potrebbe non suonare. Se hai già aggiornato, apri Turni."
            content.sound = .default
            let parts = Calendar.app.dateComponents([.year, .month, .day, .hour, .minute], from: reminder.date)
            let trigger = UNCalendarNotificationTrigger(dateMatching: parts, repeats: false)
            let request = UNNotificationRequest(identifier: "beta-\(reminder.daysBefore)", content: content, trigger: trigger)
            try? await center.add(request)
        }
    }

    /// Legge solo il valore del permesso, senza far uscire le impostazioni dal thread di fondo.
    private nonisolated static func isAllowed() async -> Bool {
        let status = await UNUserNotificationCenter.current().notificationSettings().authorizationStatus
        return status == .authorized || status == .provisional
    }
}
