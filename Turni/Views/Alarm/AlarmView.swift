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
                        // Versione di prova: servono anche le notifiche per gli avvisi di scadenza.
                        if BetaExpiry.current != nil {
                            await ChallengeNotification.requestAuthorization()
                            await BetaExpiry.refreshReminders()
                        }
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
                Text("Suona in base al turno segnato nel calendario, anche in silenzioso."
                     + (BetaExpiry.current != nil ? " Versione di prova: consenti anche le notifiche, così Turni ti avvisa prima che scada." : ""))
            }
        }
    }

    private var templatesSection: some View {
        Section {
            if templates.isEmpty {
                Text("Crea prima un turno nella scheda Turni.").foregroundStyle(.secondary)
            }
            ForEach(templates) { TemplateAlarmRow(template: $0) }
        } header: {
            Text("Turni e giorni liberi")
        } footer: {
            Text("Riposo e ferie suonano solo nei giorni segnati nel calendario. Se sposti l'inizio di un turno, la sveglia si sposta con lui.")
        }
    }

    private var snoozeSection: some View {
        Section {
            HStack(spacing: 12) {
                Text("Posticipa")
                Spacer(minLength: 0)
                if center.settings.snoozeEnabled {
                    Picker("Durata del posticipo", selection: $center.settings.snoozeMinutes) {
                        ForEach(AlarmSettings.snoozeChoices, id: \.self) { Text("\($0) min").tag($0) }
                    }
                    .labelsHidden()
                    .fixedSize()
                    .transition(.opacity)
                }
                Toggle("Posticipa", isOn: $center.settings.snoozeEnabled.animation(.snappy))
                    .labelsHidden()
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
            Text("Per spegnere la sveglia dovrai risolvere dei calcoli. Se premi stop, blocchi il telefono o chiudi l'app, torna a suonare dopo pochi secondi. Si arrende dopo un'ora.")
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

/// Turno, orario della sveglia e interruttore su un'unica riga.
private struct TemplateAlarmRow: View {
    @Bindable var template: ShiftTemplate

    /// La sveglia suona il giorno prima del turno (turni che iniziano di notte).
    private var ringsDayBefore: Bool {
        guard let minutes = template.alarmMinutes, let start = template.alarmStartMinutes else { return false }
        return minutes > start
    }

    var body: some View {
        HStack(spacing: 12) {
            ShiftBadge(template: template, size: 34)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(template.name)
                Text(ringsDayBefore ? "Il giorno prima" : template.timeRange)
                    .font(.caption)
                    .foregroundStyle(ringsDayBefore ? AnyShapeStyle(.orange) : AnyShapeStyle(.secondary))
                    .monospacedDigit()
            }
            .lineLimit(1)
            .minimumScaleFactor(0.8)
            Spacer(minLength: 0)
            if let minutes = template.alarmMinutes {
                DatePicker("Orario sveglia \(template.name)",
                           selection: clockBinding(Binding { minutes } set: { template.alarmMinutes = $0 }),
                           displayedComponents: .hourAndMinute)
                    .labelsHidden()
                    .fixedSize()
                    .transition(.opacity)
            }
            Toggle("Sveglia \(template.name)", isOn: Binding {
                template.alarmMinutes != nil
            } set: { on in
                withAnimation(.snappy) {
                    template.alarmMinutes = on ? template.defaultAlarmMinutes : nil
                }
            })
            .labelsHidden()
        }
        .alignmentGuide(.listRowSeparatorLeading) { _ in 46 }
    }
}

/// Minuti dalla mezzanotte come data, per i selettori dell'ora.
private func clockBinding(_ minutes: Binding<Int>) -> Binding<Date> {
    Binding {
        let m = minutes.wrappedValue
        return Calendar.app.date(bySettingHour: m / 60, minute: m % 60, second: 0, of: .now) ?? .now
    } set: { date in
        let c = Calendar.app.dateComponents([.hour, .minute], from: date)
        minutes.wrappedValue = (c.hour ?? 0) * 60 + (c.minute ?? 0)
    }
}

/// Orario della sveglia, con l'anticipo rispetto all'inizio del turno (assente nei giorni liberi).
struct AlarmTimePicker: View {
    @Binding var minutes: Int
    let startMinutes: Int?

    var body: some View {
        DatePicker(selection: clockBinding($minutes), displayedComponents: .hourAndMinute) {
            VStack(alignment: .leading, spacing: 2) {
                Text("Suona alle")
                if let startMinutes {
                    Text(leadText(startMinutes))
                        .font(.caption)
                        .foregroundStyle(minutes > startMinutes ? AnyShapeStyle(.orange) : AnyShapeStyle(.secondary))
                }
            }
        }
    }

    private func leadText(_ startMinutes: Int) -> String {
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
