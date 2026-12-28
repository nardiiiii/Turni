import SwiftData
import SwiftUI

struct DayDetailSheet: View {
    let date: Date

    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @Query(sort: \ShiftTemplate.sortOrder) private var templates: [ShiftTemplate]

    @State private var selected: ShiftTemplate?
    @State private var note = ""
    @State private var overtimeHours = 0
    @State private var overtimeQuarter = 0
    @State private var alarmOverride: Int?
    @State private var loaded = false

    private let columns = [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)]

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 24) {
                    // Per primo lo straordinario: è l'azione più frequente.
                    OvertimePicker(hours: $overtimeHours, minutes: $overtimeQuarter)

                    VStack(alignment: .leading, spacing: 10) {
                        Text("Turno").font(.headline)
                        LazyVGrid(columns: columns, spacing: 10) {
                            ForEach(templates) { t in
                                TemplateTile(template: t, isSelected: selected == t) {
                                    withAnimation(.snappy) {
                                        selected = (selected == t) ? nil : t
                                        alarmOverride = nil
                                    }
                                }
                            }
                        }
                        if let t = selected, !t.isDayOff {
                            Label("\(ShiftMath.durationText(t.workedMinutes)) lavorate" +
                                  (t.breakMinutes > 0 ? " · pausa \(t.breakMinutes) min" : ""),
                                  systemImage: "clock")
                                .font(.footnote)
                                .foregroundStyle(.secondary)
                        }
                    }

                    if let t = selected, !t.isDayOff, AlarmCenter.shared.settings.isEnabled {
                        DayAlarmPicker(template: t, alarmOverride: $alarmOverride)
                    }

                    VStack(alignment: .leading, spacing: 10) {
                        Text("Nota").font(.headline)
                        TextField("Cambio turno, corso, permesso…", text: $note, axis: .vertical)
                            .lineLimit(2...6)
                            .padding(14)
                            .cardBackground(radius: Style.innerRadius + 2)
                    }
                }
                .padding(20)
            }
            .background(Color(.systemGroupedBackground))
            .navigationTitle(date.longDay.capitalized(with: .it))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(role: .cancel) { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(role: .confirm) {
                        ShiftStore.set(selected, note: note, overtimeMinutes: overtimeHours * 60 + overtimeQuarter,
                                       for: date, in: context)
                        let entry = ShiftStore.entry(for: date, in: context)
                        if entry?.alarmOverride != alarmOverride { entry?.alarmOverride = alarmOverride }
                        try? context.save()
                        dismiss()
                    }
                }
            }
            .onAppear {
                guard !loaded else { return }
                loaded = true
                let entry = ShiftStore.entry(for: date, in: context)
                selected = entry?.template
                note = entry?.note ?? ""
                alarmOverride = entry?.alarmOverride
                let ot = entry?.overtimeMinutes ?? 0
                overtimeHours = min(ot / 60, OvertimePicker.maxHours)
                // Arrotonda al quarto d'ora più vicino.
                overtimeQuarter = min(45, Int((Double(ot % 60) / 15).rounded()) * 15)
            }
        }
        .presentationDetents([.medium, .large])
        .scrollIndicators(.hidden)
        .presentationDragIndicator(.visible)
    }
}

/// Sveglia del singolo giorno: come da turno, a un altro orario o disattivata.
private struct DayAlarmPicker: View {
    let template: ShiftTemplate
    @Binding var alarmOverride: Int?

    private enum Mode: Hashable { case template, custom, off }

    private var mode: Binding<Mode> {
        Binding {
            switch alarmOverride {
            case nil: .template
            case ShiftEntry.alarmOff: .off
            default: .custom
            }
        } set: { new in
            withAnimation(.snappy) {
                alarmOverride = switch new {
                case .template: nil
                case .off: ShiftEntry.alarmOff
                case .custom: template.alarmMinutes ?? AlarmPlanner.wrap(template.startMinutes - 60)
                }
            }
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Sveglia").font(.headline)
            VStack(spacing: 12) {
                Picker("Sveglia", selection: mode) {
                    Text(template.alarmMinutes.map(ShiftMath.clock) ?? "Nessuna").tag(Mode.template)
                    Text("Altro orario").tag(Mode.custom)
                    Text("Disattivata").tag(Mode.off)
                }
                .pickerStyle(.segmented)
                if let minutes = alarmOverride, minutes != ShiftEntry.alarmOff {
                    AlarmTimePicker(minutes: Binding { minutes } set: { alarmOverride = $0 },
                                    startMinutes: template.startMinutes)
                }
            }
            .padding(14)
            .cardBackground(radius: Style.innerRadius + 2)
        }
    }
}

/// Selettore straordinario: ore a sinistra, minuti in quarti d'ora a destra.
struct OvertimePicker: View {
    @Binding var hours: Int
    @Binding var minutes: Int

    static let maxHours = 12
    static let quarters = [0, 15, 30, 45]

    private var total: Int { hours * 60 + minutes }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("Straordinario").font(.headline)
                    .frame(minHeight: 44)
                Spacer()
                if total > 0 {
                    Text(ShiftMath.overtimeText(total))
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(Style.overtime)
                        .contentTransition(.numericText())
                    Button {
                        withAnimation(.snappy) { hours = 0; minutes = 0 }
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .font(.title3)
                            .foregroundStyle(.secondary)
                            .frame(width: 44, height: 44)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Azzera straordinario")
                }
            }

            HStack(spacing: 0) {
                Picker("Ore", selection: $hours) {
                    ForEach(0...Self.maxHours, id: \.self) { h in
                        Text("\(h) h").tag(h)
                    }
                }
                .pickerStyle(.wheel)
                .frame(maxWidth: .infinity)

                Picker("Minuti", selection: $minutes) {
                    ForEach(Self.quarters, id: \.self) { m in
                        Text("\(m) min").tag(m)
                    }
                }
                .pickerStyle(.wheel)
                .frame(maxWidth: .infinity)
            }
            .frame(height: 130)
            .clipped()
            .cardBackground(radius: Style.innerRadius + 2)
            .sensoryFeedback(.selection, trigger: total)
            .animation(.snappy, value: total)
        }
    }
}
