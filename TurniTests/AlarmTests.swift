import Foundation
import SwiftData
import Testing
@testable import Turni

struct AlarmTests {
    private func date(_ m: Int, _ d: Int, _ h: Int = 0, _ min: Int = 0) -> Date {
        Calendar.app.date(from: DateComponents(year: 2027, month: m, day: d, hour: h, minute: min))!
    }

    @Test func tempiDegliSquilli() {
        #expect(AlarmPlanner.backupInterval == 30)
        #expect(AlarmPlanner.backupCount == 8)
        #expect(AlarmPlanner.afterStop == 15)
        #expect(AlarmPlanner.afterExit == 10)
        #expect(AlarmPlanner.guardDelay == 25)
        #expect(AlarmPlanner.guardRefresh == 10)
        let start = date(1, 10, 5)
        let dates = AlarmPlanner.ringDates(from: start, backups: 8, fireDate: start)
        #expect(dates.count == 9)
        #expect(zip(dates, dates.dropFirst()).allSatisfy { $1.timeIntervalSince($0) == 30 })
    }

    @Test func nessunoSquilloOltreUnOra() {
        let fire = date(1, 10, 5)
        let offsets = AlarmPlanner.ringDates(from: fire.addingTimeInterval(3500), backups: 8, fireDate: fire)
            .map { $0.timeIntervalSince(fire) }
        #expect(offsets == [3500, 3530, 3560, 3590])
        #expect(AlarmPlanner.ringDates(from: fire.addingTimeInterval(3600), backups: 8, fireDate: fire)
            == [fire.addingTimeInterval(3600)])
        #expect(AlarmPlanner.ringDates(from: fire.addingTimeInterval(3601), backups: 8, fireDate: fire).isEmpty)
    }

    @Test func limiteDopoIlPosticipo() {
        let fire = date(1, 10, 5)
        // Posticipata di 9 minuti: il limite di un'ora si conta dalla nuova sveglia.
        let snoozed = fire.addingTimeInterval(540)
        #expect(AlarmPlanner.ringDates(from: snoozed.addingTimeInterval(3590), backups: 8, fireDate: snoozed)
            == [snoozed.addingTimeInterval(3590)])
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
    }

    @Test @MainActor func svegliaNeiGiorniLiberi() {
        let t = ShiftTemplate(name: "Riposo", abbreviation: "R", colorName: "green", isDayOff: true)
        let entry = ShiftEntry(date: date(1, 10), template: t)
        #expect(entry.alarmDate == nil)
        // Sempre nel giorno stesso, anche dopo l'orario di inizio salvato nel modello.
        t.alarmMinutes = 1200
        #expect(entry.alarmDate == date(1, 10, 20))
        entry.alarmOverride = 540
        #expect(entry.alarmDate == date(1, 10, 9))
        entry.alarmOverride = ShiftEntry.alarmOff
        #expect(entry.alarmDate == nil)
    }

    @Test @MainActor func ferieAggiunteUnaSolaVolta() throws {
        let container = try ModelContainer(for: ShiftTemplate.self, ShiftEntry.self,
                                           configurations: ModelConfiguration(isStoredInMemoryOnly: true))
        let context = container.mainContext
        context.insert(ShiftTemplate(name: "Mattina", abbreviation: "M", colorName: "orange", sortOrder: 5))
        ShiftStore.addVacationIfMissing(in: context)
        ShiftStore.addVacationIfMissing(in: context)
        let added = try context.fetch(FetchDescriptor<ShiftTemplate>()).filter { $0.name == "Ferie" }
        #expect(added.count == 1)
        #expect(added.first?.isDayOff == true)
        #expect(added.first?.sortOrder == 6)
    }

    @Test(arguments: MathDifficulty.allCases, MathOperation.allCases)
    func calcoliValidi(difficulty: MathDifficulty, operation: MathOperation) {
        for _ in 0..<500 {
            let p = MathProblem.random([operation], difficulty: difficulty)
            #expect(p.operation == operation)
            #expect(p.answer >= 0 && p.answer < 1_000_000)
            if operation == .division { #expect(p.left % p.right == 0) }
            let choices = p.choices()
            #expect(choices.count == 3 && Set(choices).count == 3)
            #expect(choices.contains(p.answer) && choices.allSatisfy { $0 >= 0 })
        }
    }
}
