import Foundation
import SwiftData
import Testing
@testable import Turni

@MainActor
struct BackupTests {
    private func makeContainer() throws -> ModelContainer {
        try ModelContainer(for: ShiftTemplate.self, ShiftEntry.self,
                           configurations: ModelConfiguration(isStoredInMemoryOnly: true))
    }

    private func date(_ month: Int, _ day: Int) -> Date {
        Calendar.app.date(from: DateComponents(year: 2027, month: month, day: day))!
    }

    private func fill(_ context: ModelContext) throws {
        let morning = ShiftTemplate(name: "Mattina", abbreviation: "M", colorName: "#C1A6DA",
                                    startMinutes: 360, endMinutes: 840, breakMinutes: 30, sortOrder: 0)
        morning.alarmMinutes = 285
        let rest = ShiftTemplate(name: "Riposo", abbreviation: "R", colorName: "green", isDayOff: true, sortOrder: 1)
        context.insert(morning)
        context.insert(rest)
        let first = ShiftEntry(date: date(3, 28), template: morning, note: "Corso", overtimeMinutes: 90)
        first.alarmOverride = ShiftEntry.alarmOff
        context.insert(first)
        context.insert(ShiftEntry(date: date(3, 29), template: rest))
        context.insert(ShiftEntry(date: date(3, 30), note: "Solo nota"))
        try context.save()
    }

    @Test func andataERitorno() throws {
        let source = try makeContainer(), target = try makeContainer()
        try fill(source.mainContext)
        ShiftStore.seedDefaultsIfNeeded(in: target.mainContext)
        target.mainContext.insert(ShiftEntry(date: date(1, 1), note: "Da sostituire"))

        var backup = try Backup.make(from: source.mainContext)
        backup.alarm = AlarmSettings(isEnabled: true, snoozeMinutes: 15)
        let decoded = try Backup.decode(backup.encoded())
        #expect(decoded == backup)
        try decoded.restore(in: target.mainContext)

        var copy = try Backup.make(from: target.mainContext)
        copy.alarm = backup.alarm
        #expect(copy == backup)
        #expect(copy.days.count == 3 && copy.templates.count == 2)
        let entry = try #require(ShiftStore.entry(for: date(3, 28), in: target.mainContext))
        #expect(entry.template?.name == "Mattina" && entry.overtimeMinutes == 90)
        #expect(entry.alarmOverride == ShiftEntry.alarmOff)
    }

    @Test func fileNonValidi() throws {
        #expect(throws: Backup.Failure.self) { try Backup.decode(Data("ciao".utf8)) }
        #expect(throws: Backup.Failure.self) { try Backup.decode(Data(#"{"app":"Altro","version":1}"#.utf8)) }
        #expect(throws: Backup.Failure.self) { try Backup.decode(Data(#"{"app":"Turni","version":99}"#.utf8)) }
    }

    @Test func backupDanneggiatoNonToccaIDati() throws {
        let container = try makeContainer()
        try fill(container.mainContext)
        let before = try Backup.make(from: container.mainContext)
        for (day, template) in [("2027-02-31", 0), ("2027-02-01", 9)] {
            var broken = before
            broken.days.append(.init(date: day, template: template, note: "", overtimeMinutes: 0))
            #expect(throws: Backup.Failure.self) { try broken.restore(in: container.mainContext) }
        }
        #expect(try Backup.make(from: container.mainContext) == before)
    }
}
