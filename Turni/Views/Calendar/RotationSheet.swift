import SwiftData
import SwiftUI

/// Applica una sequenza ciclica (es. M M P P N N R R) a un periodo.
struct RotationSheet: View {
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @Query(sort: \ShiftTemplate.sortOrder) private var templates: [ShiftTemplate]

    @State private var pattern: [ShiftTemplate] = []
    @State private var start: Date
    @State private var end: Date
    @State private var overwrite = true

    init(startDate: Date) {
        _start = State(initialValue: startDate.startOfDay)
        _end = State(initialValue: startDate.adding(months: 3).adding(days: -1).startOfDay)
    }

    private var dayCount: Int {
        (Calendar.app.dateComponents([.day], from: start.startOfDay, to: end.startOfDay).day ?? -1) + 1
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    if pattern.isEmpty {
                        Text("Tocca i turni qui sotto per comporre la sequenza.")
                            .foregroundStyle(.secondary)
                    } else {
                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: 6) {
                                ForEach(Array(pattern.enumerated()), id: \.offset) { index, t in
                                    VStack(spacing: 4) {
                                        ShiftBadge(template: t, size: 36)
                                        Text("\(index + 1)").font(.caption2).foregroundStyle(.secondary)
                                    }
                                    .transition(.scale.combined(with: .opacity))
                                }
                            }
                            .padding(.vertical, 4)
                        }
                    }
                } header: {
                    Text("Sequenza")
                } footer: {
                    if !pattern.isEmpty {
                        Text("Ciclo di \(pattern.count) giorni, ripetuto per tutto il periodo.")
                    }
                }

                Section("Aggiungi") {
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 64), spacing: 10)], spacing: 12) {
                        ForEach(templates) { t in
                            Button {
                                withAnimation(.snappy) { pattern.append(t) }
                            } label: {
                                VStack(spacing: 4) {
                                    ShiftBadge(template: t, size: 40)
                                    Text(t.name).font(.caption).lineLimit(1).foregroundStyle(.primary)
                                }
                                .frame(minWidth: 44, minHeight: 44)
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel("Aggiungi \(t.name)")
                        }
                    }
                    .padding(.vertical, 6)
                    .sensoryFeedback(.selection, trigger: pattern.count)

                    if !pattern.isEmpty {
                        HStack {
                            Button("Rimuovi ultimo", systemImage: "delete.left") {
                                withAnimation(.snappy) { _ = pattern.popLast() }
                            }
                            Spacer()
                            Button("Svuota", role: .destructive) {
                                withAnimation(.snappy) { pattern.removeAll() }
                            }
                        }
                        .buttonStyle(.borderless)
                    }
                }

                Section {
                    DatePicker("Dal", selection: $start, displayedComponents: .date)
                    DatePicker("Al", selection: $end, in: start..., displayedComponents: .date)
                    Toggle("Sovrascrivi turni esistenti", isOn: $overwrite)
                } header: {
                    Text("Periodo")
                } footer: {
                    if dayCount > 0 {
                        Text("Verranno pianificati \(dayCount) giorni.")
                    }
                }
            }
            .navigationTitle("Rotazione")
            .navigationBarTitleDisplayMode(.inline)
            .presentationDragIndicator(.visible)
            .scrollIndicators(.hidden)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(role: .cancel) { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Applica", role: .confirm) {
                        ShiftStore.applyRotation(pattern, from: start, through: end,
                                                 overwrite: overwrite, in: context)
                        dismiss()
                    }
                    .disabled(pattern.isEmpty || dayCount <= 0)
                }
            }
        }
    }
}
