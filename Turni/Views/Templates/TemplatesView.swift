import SwiftData
import SwiftUI

struct TemplatesView: View {
    @Environment(\.modelContext) private var context
    @Query(sort: \ShiftTemplate.sortOrder) private var templates: [ShiftTemplate]

    @State private var editing: ShiftTemplate?
    @State private var creating = false

    var body: some View {
        NavigationStack {
            List {
                Section {
                    ForEach(templates) { t in
                        Button { editing = t } label: { row(t) }
                            .buttonStyle(.plain)
                    }
                    .onMove(perform: move)
                    .onDelete(perform: delete)
                } footer: {
                    if !templates.isEmpty {
                        Text("Tieni premuto e trascina per riordinare. L'ordine è lo stesso del pennello nel calendario.")
                    }
                }
            }
            .overlay {
                if templates.isEmpty {
                    ContentUnavailableView {
                        Label("Nessun turno", systemImage: "clock.badge.questionmark")
                    } description: {
                        Text("Crea i tipi di turno che fai, ad esempio Mattina, Pomeriggio o Notte.")
                    } actions: {
                        Button("Nuovo turno") { creating = true }
                            .buttonStyle(.borderedProminent)
                    }
                }
            }
            .scrollsBelowTitle()
            .background(Color(.systemGroupedBackground).ignoresSafeArea())
            .navigationTitle("Turni")
            .navigationBarTitleDisplayMode(.inline)
            .clearTitleBar()
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    if !templates.isEmpty { EditButton() }
                }
                ToolbarItem(placement: .topBarTrailing) { BackupMenu() }
                ToolbarItem(placement: .topBarTrailing) {
                    Button { creating = true } label: { Image(systemName: "plus") }
                        .accessibilityLabel("Nuovo turno")
                }
            }
            #if DEBUG
            .onAppear {
                if ProcessInfo.processInfo.arguments.contains("-openTemplate") { editing = templates.first }
            }
            #endif
            .sheet(item: $editing) { t in
                TemplateEditorView(template: t)
            }
            .sheet(isPresented: $creating) {
                TemplateEditorView(template: nil, nextSortOrder: (templates.map(\.sortOrder).max() ?? -1) + 1)
            }
        }
    }

    private func row(_ t: ShiftTemplate) -> some View {
        HStack(spacing: 14) {
            ShiftBadge(template: t, size: 40)
            VStack(alignment: .leading, spacing: 2) {
                Text(t.name).font(.body.weight(.semibold))
                Text(t.timeRange).font(.subheadline).foregroundStyle(.secondary).monospacedDigit()
            }
            Spacer()
            if !t.isDayOff {
                Text(ShiftMath.durationText(t.workedMinutes))
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
        }
        .contentShape(Rectangle())
        .padding(.vertical, 4)
    }

    private func move(from source: IndexSet, to destination: Int) {
        var ordered = templates
        ordered.move(fromOffsets: source, toOffset: destination)
        for (i, t) in ordered.enumerated() { t.sortOrder = i }
    }

    private func delete(at offsets: IndexSet) {
        offsets.map { templates[$0] }.forEach(context.delete)
    }
}
