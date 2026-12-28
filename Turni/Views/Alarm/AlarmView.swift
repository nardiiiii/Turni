import SwiftData
import SwiftUI

/// Scheda Sveglia: orari per turno, posticipo e calcoli per spegnerla.
struct AlarmView: View {
    @Environment(\.openURL) private var openURL
    @Query(sort: \ShiftTemplate.sortOrder) private var templates: [ShiftTemplate]
    @State private var center = AlarmCenter.shared
    @State private var tryingChallenge = false
    @State private var testScheduled = false
    @State private var openDay: OpenDay?

    private struct OpenDay: Identifiable {
        let id: Date
    }

    private var workTemplates: [ShiftTemplate] { templates.filter { !$0.isDayOff } }

    var body: some View {
        NavigationStack {
            Form {
                mainSection
                if center.settings.isEnabled {
                    templatesSection
                    snoozeSection
                    challengeSection
                    upcomingSection
                    testSection
                }
            }
            .scrollsBelowTitle()
            .background(Color(.systemGroupedBackground).ignoresSafeArea())
            .navigationTitle("Sveglia")
            .navigationBarTitleDisplayMode(.inline)
            .clearTitleBar()
            .fullScreenCover(isPresented: $tryingChallenge) { ChallengeView(wake: nil) }
            .sheet(item: $openDay) { DayDetailSheet(date: $0.id) }
        }
    }

    // MARK: Sezioni

    private var mainSection: some View {
        Section {
            Toggle("Sveglia automatica", isOn: Binding {
                center.settings.isEnabled
            } set: { on in
                withAnimation { center.settings.isEnabled = on }
                if on {
                    Task {
                        await center.requestAuthorization()
                        center.requestSync()
                    }
                }
            })
            if center.settings.isEnabled, center.authorization == .denied {
                Button("Consenti le sveglie in Impostazioni") {
                    if let url = URL(string: UIApplication.openSettingsURLString) { openURL(url) }
                }
            }
        } footer: {
            if let error = center.errorMessage {
                Text(error).foregroundStyle(.red)
            } else if center.settings.isEnabled, center.authorization == .denied {
                Text("Senza il permesso di iOS nessuna sveglia può suonare.").foregroundStyle(.red)
            } else {
                Text("Suona in base al turno segnato nel calendario, anche in silenzioso.")
            }
        }
    }

    private var templatesSection: some View {
        Section {
            if workTemplates.isEmpty {
                Text("Crea prima un turno nella scheda Turni.").foregroundStyle(.secondary)
            }
            ForEach(workTemplates) { TemplateAlarmRow(template: $0) }
        } header: {
            Text("Orario per turno")
        } footer: {
            Text("Nei giorni liberi non suona. Se sposti l'inizio di un turno, la sveglia si sposta con lui.")
        }
    }

    private var snoozeSection: some View {
        Section {
            Toggle("Posticipa", isOn: $center.settings.snoozeEnabled.animation())
            if center.settings.snoozeEnabled {
                Picker("Durata", selection: $center.settings.snoozeMinutes) {
                    ForEach(AlarmSettings.snoozeChoices, id: \.self) { Text("\($0) min").tag($0) }
                }
            }
        } footer: {
            if center.settings.snoozeEnabled, center.settings.challengeEnabled {
                Text("Con i calcoli attivi, il pulsante Posticipa è nella schermata dei calcoli.")
            }
        }
    }

    private var challengeSection: some View {
        Section {
            Toggle("Calcoli per spegnerla", isOn: $center.settings.challengeEnabled.animation())
                .task(id: center.settings.challengeEnabled) {
                    if center.settings.challengeEnabled { await ChallengeNotification.requestAuthorization() }
                }
            if center.settings.challengeEnabled {
                Stepper(value: $center.settings.challengeCount, in: 1...20) {
                    LabeledContent("Quantità", value: "\(center.settings.challengeCount)")
                }
                Picker("Difficoltà", selection: $center.settings.difficulty) {
                    ForEach(MathDifficulty.allCases) { Text($0.title).tag($0) }
                }
                .pickerStyle(.segmented)
                ForEach(MathOperation.allCases) { operation in
                    Toggle(isOn: binding(for: operation)) {
                        Label(operation.title, systemImage: operation.systemImage)
                    }
                    // Almeno un'operazione resta sempre attiva.
                    .disabled(center.settings.operations == [operation])
                }
                Button("Prova i calcoli") { tryingChallenge = true }
            }
        } footer: {
            if center.settings.challengeEnabled {
                Text("Continua a suonare anche se premi stop, esci dall'app o blocchi il telefono, e una notifica ti riporta ai calcoli. Se chiudi l'app riparte entro pochi secondi. Si arrende dopo un'ora.")
            }
        }
    }

    private var upcomingSection: some View {
        Section {
            let upcoming = center.upcoming
            if upcoming.isEmpty {
                Text("Nessuna sveglia in programma").foregroundStyle(.secondary)
            }
            ForEach(upcoming.prefix(7)) { wake in
                Button { openDay = shiftDay(of: wake).map(OpenDay.init) } label: {
                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(wake.fireDate.longDay.capitalized(with: .it))
                            Text(wake.title).font(.caption).foregroundStyle(.secondary)
                        }
                        Spacer()
                        Text(wake.fireDate.clockText)
                            .font(.title3.weight(.semibold))
                            .monospacedDigit()
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
        } header: {
            Text("Prossime sveglie")
        } footer: {
            if let last = center.upcoming.last {
                Text("Tocca un giorno per cambiarla o disattivarla. Programmate fino a \(last.fireDate.longDay): apri l'app ogni tanto per aggiungere le successive.")
            }
        }
    }

    private var testSection: some View {
        Section {
            Button("Fai suonare una prova tra 10 secondi") {
                Task {
                    await center.scheduleTest()
                    testScheduled = center.wakes.contains { $0.isTest && !$0.ringIDs.isEmpty }
                }
            }
        } footer: {
            if testScheduled { Text("Prova programmata: blocca il telefono per vederla come al mattino.") }
        }
    }

    // MARK: Supporto

    private func binding(for operation: MathOperation) -> Binding<Bool> {
        Binding {
            center.settings.operations.contains(operation)
        } set: { on in
            if on {
                center.settings.operations.insert(operation)
            } else if center.settings.operations.count > 1 {
                center.settings.operations.remove(operation)
            }
        }
    }

    /// Il giorno del turno può essere quello dopo la sveglia (turni che iniziano di notte).
    private func shiftDay(of wake: Wake) -> Date? {
        let day = wake.fireDate.startOfDay
        guard let context = center.container?.mainContext else { return nil }
        let match = [day, day.adding(days: 1)].first {
            ShiftStore.entry(for: $0, in: context)?.alarmDate == wake.fireDate
        }
        return match ?? day
    }
}

private struct TemplateAlarmRow: View {
    @Bindable var template: ShiftTemplate

    var body: some View {
        Toggle(isOn: Binding {
            template.alarmMinutes != nil
        } set: { on in
            withAnimation {
                template.alarmMinutes = on ? AlarmPlanner.wrap(template.startMinutes - 60) : nil
            }
        }) {
            HStack(spacing: 12) {
                ShiftBadge(template: template, size: 34)
                VStack(alignment: .leading, spacing: 2) {
                    Text(template.name)
                    Text(template.timeRange).font(.caption).foregroundStyle(.secondary).monospacedDigit()
                }
            }
        }
        if let minutes = template.alarmMinutes {
            AlarmTimePicker(minutes: Binding { minutes } set: { template.alarmMinutes = $0 },
                            startMinutes: template.startMinutes)
        }
    }
}

/// Orario della sveglia, con l'anticipo rispetto all'inizio del turno.
struct AlarmTimePicker: View {
    @Binding var minutes: Int
    let startMinutes: Int

    var body: some View {
        DatePicker(selection: Binding {
            Calendar.app.date(bySettingHour: minutes / 60, minute: minutes % 60, second: 0, of: .now) ?? .now
        } set: { date in
            let c = Calendar.app.dateComponents([.hour, .minute], from: date)
            minutes = (c.hour ?? 0) * 60 + (c.minute ?? 0)
        }, displayedComponents: .hourAndMinute) {
            VStack(alignment: .leading, spacing: 2) {
                Text("Suona alle")
                Text(leadText)
                    .font(.caption)
                    .foregroundStyle(minutes > startMinutes ? AnyShapeStyle(.orange) : AnyShapeStyle(.secondary))
            }
        }
    }

    private var leadText: String {
        let lead = AlarmPlanner.lead(alarmMinutes: minutes, startMinutes: startMinutes)
        if lead == 0 { return "All'inizio del turno" }
        return "\(ShiftMath.durationText(lead)) prima" + (minutes > startMinutes ? ", il giorno precedente" : "")
    }
}

extension Date {
    /// "04:45"
    var clockText: String {
        let c = Calendar.app.dateComponents([.hour, .minute], from: self)
        return ShiftMath.clock((c.hour ?? 0) * 60 + (c.minute ?? 0))
    }
}
