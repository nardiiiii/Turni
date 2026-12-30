import SwiftData
import SwiftUI

struct TemplateEditorView: View {
    let template: ShiftTemplate?
    var nextSortOrder = 0

    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss

    @State private var name = ""
    @State private var abbreviation = ""
    @State private var colorName = "blue"
    @State private var start = 8 * 60
    @State private var end = 16 * 60
    @State private var breakMinutes = 0
    @State private var isDayOff = false
    @State private var confirmDelete = false

    init(template: ShiftTemplate?, nextSortOrder: Int = 0) {
        self.template = template
        self.nextSortOrder = nextSortOrder
        if let t = template {
            _name = State(initialValue: t.name)
            _abbreviation = State(initialValue: t.abbreviation)
            _colorName = State(initialValue: t.colorName)
            _start = State(initialValue: t.startMinutes)
            _end = State(initialValue: t.endMinutes)
            _breakMinutes = State(initialValue: t.breakMinutes)
            _isDayOff = State(initialValue: t.isDayOff)
        }
    }

    private var preview: ShiftTemplate {
        ShiftTemplate(name: name.isEmpty ? "Turno" : name, abbreviation: abbreviation, colorName: colorName,
                      startMinutes: start, endMinutes: end, breakMinutes: breakMinutes, isDayOff: isDayOff)
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    HStack {
                        Spacer()
                        VStack(spacing: 10) {
                            ShiftBadge(template: preview, size: 72)
                            Text(preview.timeRange).font(.subheadline).foregroundStyle(.secondary).monospacedDigit()
                        }
                        Spacer()
                    }
                    .listRowBackground(Color.clear)
                }

                Section {
                    TextField("Nome (es. Mattina)", text: $name)
                    TextField("Sigla (es. M)", text: $abbreviation)
                        .textInputAutocapitalization(.characters)
                        .onChange(of: abbreviation) { _, new in
                            if new.count > 3 { abbreviation = String(new.prefix(3)) }
                        }
                }

                Section {
                    LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 0), count: 7), spacing: 2) {
                        ForEach(ShiftPalette.names, id: \.self) { c in
                            Button {
                                withAnimation(.snappy) { colorName = c }
                            } label: {
                                Circle()
                                    .fill(ShiftPalette.color(c).gradient)
                                    .frame(width: 34, height: 34)
                                    .overlay {
                                        if c == colorName {
                                            Image(systemName: "checkmark")
                                                .font(.caption.weight(.bold))
                                                .foregroundStyle(ShiftPalette.onColor(c))
                                        }
                                    }
                                    .frame(width: 44, height: 44)
                                    .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel("Colore \(c)")
                            .accessibilityAddTraits(c == colorName ? .isSelected : [])
                        }
                    }
                    .padding(.vertical, 6)
                    .sensoryFeedback(.selection, trigger: colorName)

                    HStack {
                        Label("Personalizzato", systemImage: "paintpalette")
                        Spacer()
                        if ShiftPalette.isCustom(colorName) {
                            Image(systemName: "checkmark")
                                .font(.footnote.weight(.bold))
                                .foregroundStyle(.tint)
                        }
                        ColorPicker("Personalizzato", selection: customColor, supportsOpacity: false)
                            .labelsHidden()
                    }
                } header: {
                    Text("Colore")
                }

                Section {
                    Toggle("Giorno libero", isOn: $isDayOff.animation())
                } footer: {
                    Text("Riposo, ferie o permesso: non conta nelle ore lavorate.")
                }

                if !isDayOff {
                    Section {
                        DatePicker("Inizio", selection: timeBinding($start), displayedComponents: .hourAndMinute)
                        DatePicker("Fine", selection: timeBinding($end), displayedComponents: .hourAndMinute)
                        Stepper(value: $breakMinutes, in: 0...240, step: 5) {
                            HStack {
                                Text("Pausa")
                                Spacer()
                                Text(breakMinutes == 0 ? "Nessuna" : "\(breakMinutes) min")
                                    .foregroundStyle(.secondary)
                                    .monospacedDigit()
                            }
                        }
                    } header: {
                        Text("Orario")
                    } footer: {
                        let p = preview
                        Text("\(ShiftMath.durationText(p.workedMinutes)) lavorate" +
                             (p.isOvernight ? " · termina il giorno dopo" : "") +
                             (p.nightMinutes > 0 ? " · \(ShiftMath.durationText(p.nightMinutes)) notturne" : ""))
                    }
                }

                if template != nil {
                    Section {
                        Button("Elimina turno", role: .destructive) { confirmDelete = true }
                    }
                }
            }
            .navigationTitle(template == nil ? "Nuovo turno" : "Modifica turno")
            .navigationBarTitleDisplayMode(.inline)
            .scrollIndicators(.hidden)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(role: .cancel) { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Salva", role: .confirm, action: save)
                        .disabled(name.trimmingCharacters(in: .whitespaces).isEmpty)
                }
            }
            .confirmationDialog("Eliminare questo turno?", isPresented: $confirmDelete, titleVisibility: .visible) {
                Button("Elimina", role: .destructive) {
                    if let template { context.delete(template) }
                    dismiss()
                }
            } message: {
                Text("I giorni del calendario con questo turno torneranno vuoti.")
            }
        }
    }

    private func save() {
        let t = template ?? {
            let new = ShiftTemplate(name: "", abbreviation: "", colorName: colorName, sortOrder: nextSortOrder)
            context.insert(new)
            return new
        }()
        t.name = name.trimmingCharacters(in: .whitespaces)
        t.abbreviation = abbreviation.trimmingCharacters(in: .whitespaces)
        t.colorName = colorName
        let shift = start - t.startMinutes
        if t.isDayOff != isDayOff {
            // Tra turno e giorno libero l'orario della sveglia non ha più senso: si riparte da zero.
            t.alarmMinutes = nil
            for entry in t.entries ?? [] where entry.alarmOverride != nil { entry.alarmOverride = nil }
        } else if !isDayOff, shift != 0 {
            // La sveglia mantiene lo stesso anticipo quando cambia l'inizio del turno.
            if let alarm = t.alarmMinutes { t.alarmMinutes = AlarmPlanner.wrap(alarm + shift) }
            for entry in t.entries ?? [] {
                if let alarm = entry.alarmOverride, alarm != ShiftEntry.alarmOff {
                    entry.alarmOverride = AlarmPlanner.wrap(alarm + shift)
                }
            }
        }
        t.startMinutes = start
        t.endMinutes = end
        t.breakMinutes = breakMinutes
        t.isDayOff = isDayOff
        dismiss()
    }

    private var customColor: Binding<Color> {
        Binding {
            ShiftPalette.color(colorName)
        } set: { color in
            colorName = ShiftPalette.hex(from: color)
        }
    }

    private func timeBinding(_ minutes: Binding<Int>) -> Binding<Date> {
        Binding {
            Calendar.app.date(bySettingHour: minutes.wrappedValue / 60, minute: minutes.wrappedValue % 60,
                              second: 0, of: .now) ?? .now
        } set: { date in
            let c = Calendar.app.dateComponents([.hour, .minute], from: date)
            minutes.wrappedValue = (c.hour ?? 0) * 60 + (c.minute ?? 0)
        }
    }
}
