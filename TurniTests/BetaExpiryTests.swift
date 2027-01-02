import Foundation
import Testing
@testable import Turni

struct BetaExpiryTests {
    private static let utc: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC")!
        return calendar
    }()

    private var expectedExpiry: Date {
        Self.utc.date(from: DateComponents(year: 2027, month: 4, day: 2))!
    }

    private func buildExpiry() -> BetaExpiry {
        BetaExpiry(buildDate: "2027-01-02")!
    }

    @Test func scadenzaDopo90Giorni() {
        #expect(buildExpiry().expiry == expectedExpiry)
    }

    @Test(arguments: [15, 14, 7, 2, 0])
    func giorniRimasti(_ n: Int) {
        let expiry = buildExpiry()
        let now = expiry.expiry.adding(days: -n)
        #expect(expiry.daysLeft(at: now) == n)
        #expect(expiry.isExpiring(at: now) == (n <= 14))
    }

    @Test(arguments: [nil, "", "ciao", "2027-13-01", "2027-02-30", "2027-1-2", "$(BETA_BUILD_DATE)"] as [String?])
    func dataAssenteONonValida(_ buildDate: String?) {
        #expect(BetaExpiry(buildDate: buildDate) == nil)
    }

    @Test func avvisiAlle18() {
        let expiry = buildExpiry()
        let now = expiry.expiry.adding(days: -60)
        let reminders = expiry.reminders(after: now)
        #expect(reminders.map(\.daysBefore) == [14, 7, 2])
        for reminder in reminders {
            #expect(Calendar.app.component(.hour, from: reminder.date) == 18)
            #expect(Calendar.app.component(.minute, from: reminder.date) == 0)
            #expect(reminder.date.startOfDay == expiry.expiry.startOfDay.adding(days: -reminder.daysBefore))
        }
    }

    @Test func avvisiPassatiSaltati() {
        let expiry = buildExpiry()
        let fiveDaysBefore = expiry.expiry.adding(days: -5)
        #expect(expiry.reminders(after: fiveDaysBefore).map(\.daysBefore) == [2])
        #expect(expiry.reminders(after: expiry.expiry).isEmpty)
    }
}
