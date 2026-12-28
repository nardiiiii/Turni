import Foundation
import Testing
@testable import Turni

struct ShiftMathTests {
    @Test func durataTurnoDiurno() {
        #expect(ShiftMath.duration(start: 6 * 60, end: 14 * 60) == 8 * 60)
    }

    @Test func durataTurnoNotturno() {
        #expect(ShiftMath.duration(start: 22 * 60, end: 6 * 60) == 8 * 60)
    }

    @Test func inizioUgualeFineSono24Ore() {
        #expect(ShiftMath.duration(start: 8 * 60, end: 8 * 60) == 24 * 60)
    }

    @Test func pausaSottratta() {
        #expect(ShiftMath.worked(start: 8 * 60, end: 17 * 60, breakMinutes: 60) == 8 * 60)
    }

    static let nightCases: [(Int, Int, Int)] = [
        (1320, 360, 480),  // 22–06: notte piena
        (360, 840, 0),     // mattina
        (840, 1320, 0),    // pomeriggio
        (1200, 120, 240),  // 20–02 → 22–02
        (0, 480, 360),     // 00–08 → 00–06
        (300, 780, 60),    // 05–13 → 05–06
    ]

    @Test(arguments: nightCases)
    func oreNotturne(start: Int, end: Int, expected: Int) {
        #expect(ShiftMath.nightMinutes(start: start, end: end) == expected)
    }

    @Test func straordinarioBreve() {
        #expect(ShiftMath.compactOvertime(120) == "+2 H")
        #expect(ShiftMath.compactOvertime(150) == "+2,5 H")
        #expect(ShiftMath.compactOvertime(135) == "+2,15 H")
        #expect(ShiftMath.compactOvertime(45) == "+0,45 H")
    }

    @Test func formattazione() {
        #expect(ShiftMath.clock(6 * 60 + 5) == "06:05")
        #expect(ShiftMath.durationText(450) == "7 h 30 min")
        #expect(ShiftMath.durationText(480) == "8 h")
    }
}

@Suite struct HolidaysTests {
    @Test func pasqua() {
        #expect(Holidays.easterSunday(year: 2026) == (4, 5))
        #expect(Holidays.easterSunday(year: 2027) == (3, 28))
        #expect(Holidays.easterSunday(year: 2024) == (3, 31))
    }

    @Test func festivita() {
        let cal = Calendar.app
        func d(_ y: Int, _ m: Int, _ day: Int) -> Date { cal.date(from: DateComponents(year: y, month: m, day: day))! }
        #expect(Holidays.isHoliday(d(2026, 12, 25)))
        #expect(Holidays.isHoliday(d(2026, 12, 8)))
        #expect(Holidays.isHoliday(d(2026, 4, 6)))   // Pasquetta 2026
        #expect(Holidays.isHoliday(d(2024, 4, 1)))   // Pasquetta dopo Pasqua il 31 marzo
        #expect(!Holidays.isHoliday(d(2026, 12, 9)))
    }
}
