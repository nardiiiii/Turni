import Foundation
import Testing
@testable import Turni

struct AlarmTests {
    private func date(_ m: Int, _ d: Int, _ h: Int = 0, _ min: Int = 0) -> Date {
        Calendar.app.date(from: DateComponents(year: 2027, month: m, day: d, hour: h, minute: min))!
    }

    @Test func svegliaStessoGiorno() {
        #expect(AlarmPlanner.fireDate(day: date(1, 10), alarmMinutes: 285, startMinutes: 360) == date(1, 10, 4, 45))
        #expect(AlarmPlanner.fireDate(day: date(1, 10), alarmMinutes: 1230, startMinutes: 1320) == date(1, 10, 20, 30))
    }

    @Test func svegliaLaSeraPrima() {
        #expect(AlarmPlanner.fireDate(day: date(1, 10), alarmMinutes: 1380, startMinutes: 30) == date(1, 9, 23))
        #expect(AlarmPlanner.lead(alarmMinutes: 1380, startMinutes: 30) == 90)
    }

    @Test func oraLegale() {
        // 28 marzo 2027: alle 02:00 si passa alle 03:00.
        #expect(AlarmPlanner.fireDate(day: date(3, 28), alarmMinutes: 285, startMinutes: 360) == date(3, 28, 4, 45))
    }

    @Test @MainActor func eccezioneDelGiorno() {
        let t = ShiftTemplate(name: "Mattina", abbreviation: "M", colorName: "orange", startMinutes: 360, endMinutes: 840)
        let entry = ShiftEntry(date: date(1, 10), template: t)
        #expect(entry.alarmDate == nil)
        t.alarmMinutes = 285
        #expect(entry.alarmDate == date(1, 10, 4, 45))
        entry.alarmOverride = 300
        #expect(entry.alarmDate == date(1, 10, 5))
        entry.alarmOverride = ShiftEntry.alarmOff
        #expect(entry.alarmDate == nil)
        entry.alarmOverride = nil
        t.isDayOff = true
        #expect(entry.alarmDate == nil)
    }

    @Test(arguments: MathDifficulty.allCases, MathOperation.allCases)
    func calcoliValidi(difficulty: MathDifficulty, operation: MathOperation) {
        for _ in 0..<500 {
            let p = MathProblem.random([operation], difficulty: difficulty)
            #expect(p.operation == operation)
            #expect(p.answer >= 0 && p.answer < 1_000_000)
            if operation == .division { #expect(p.left % p.right == 0) }
        }
    }
}
