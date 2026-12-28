import SwiftData
import SwiftUI

struct CalendarView: View {
    var reselect = 0

    @Environment(\.modelContext) private var context
    @Query(sort: \ShiftTemplate.sortOrder) private var templates: [ShiftTemplate]

    @State private var month = Date.now.monthInterval.start
    @State private var brush: Brush?
    @State private var selectedDay: DaySelection?
    @State private var showRotation = false
    @State private var paintTick = 0

    private var isCurrentMonth: Bool { month == Date.now.monthInterval.start }

    var body: some View {
        NavigationStack {
            VStack(spacing: 8) {
                WeekdayHeader()
                    .padding(.horizontal, 12)

                // Mesi a pagine: la griglia occupa tutto lo spazio verticale disponibile.
                MonthPager(month: $month) { m in
                    GeometryReader { geo in
                        MonthGrid(month: m, height: geo.size.height, onTap: tap)
                    }
                    .padding(.horizontal, 12)
                }
            }
            .padding(.top, 4)
            .padding(.bottom, 10)
            .returnToCurrentMonth(month: $month, on: reselect)
            .background(Color(.systemBackground))
            .navigationTitle(month.monthTitleCapitalized)
            .navigationBarTitleDisplayMode(.inline)
            .clearTitleBar()
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("Oggi") { month = Date.now.monthInterval.start }
                    .disabled(isCurrentMonth)
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Applica rotazione", systemImage: "arrow.triangle.2.circlepath") {
                        showRotation = true
                    }
                }
            }
            // Pennello: controllo fluttuante in Liquid Glass sopra il contenuto.
            .safeAreaInset(edge: .bottom) { brushBar }
            .sheet(item: $selectedDay) { selection in
                DayDetailSheet(date: selection.date)
            }
            .sheet(isPresented: $showRotation) {
                RotationSheet(startDate: max(Date.now.startOfDay, month))
            }
            .sensoryFeedback(.impact(weight: .light), trigger: paintTick)
            #if DEBUG
            .onAppear {
                if ProcessInfo.processInfo.arguments.contains("-openDay") {
                    selectedDay = DaySelection(date: Date.now.startOfDay.adding(days: -8))
                }
                if ProcessInfo.processInfo.arguments.contains("-brush"), let t = templates.first {
                    brush = .template(t)
                }
            }
            #endif
        }
    }

    private func tap(_ day: Date, current: ShiftEntry?) {
        switch brush {
        case .none:
            selectedDay = DaySelection(date: day)
        case .eraser:
            ShiftStore.assign(nil, to: day, existing: current, in: context)
            paintTick += 1
        case .template(let t):
            // Toccare di nuovo un giorno con lo stesso turno lo rimuove.
            ShiftStore.assign(current?.template == t ? nil : t, to: day, existing: current, in: context)
            paintTick += 1
        }
    }

    // MARK: Pennello

    private var brushBar: some View {
        Group {
            if templates.isEmpty {
                Label("Crea i tuoi turni nella scheda Turni", systemImage: "info.circle")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .padding(.horizontal, 20)
                    .padding(.vertical, 14)
            } else {
                ViewThatFits(in: .horizontal) {
                    brushRow
                    ScrollView(.horizontal, showsIndicators: false) {
                        brushRow
                    }
                    .clipShape(Capsule())
                }
            }
        }
        .functionalGlass(in: Capsule())
        .padding(.horizontal, 16)
        .padding(.bottom, 6)
    }

    private func toggle(_ b: Brush) {
        withAnimation(.snappy) { brush = (brush == b) ? nil : b }
    }

    private var brushRow: some View {
        HStack(spacing: 10) {
            ForEach(templates) { t in
                brushButton(isOn: brush == .template(t), tint: t.color, label: t.name) {
                    toggle(.template(t))
                } content: {
                    ShiftBadge(template: t, size: 40)
                }
            }
            brushButton(isOn: brush == .eraser, tint: .secondary, label: "Cancella") {
                toggle(.eraser)
            } content: {
                Image(systemName: "eraser.fill")
                    .font(.body.weight(.semibold))
                    .foregroundStyle(.secondary)
                    .frame(width: 40, height: 40)
            }
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 8)
        .sensoryFeedback(.selection, trigger: brush)
    }

    private func brushButton<Content: View>(isOn: Bool, tint: Color, label: String,
                                            action: @escaping () -> Void,
                                            @ViewBuilder content: () -> Content) -> some View {
        Button(action: action) {
            content()
                .padding(3)
                .overlay {
                    RoundedRectangle(cornerRadius: 15, style: .continuous)
                        .strokeBorder(isOn ? AnyShapeStyle(tint) : AnyShapeStyle(.clear), lineWidth: 2.5)
                }
                .scaleEffect(isOn ? 1.08 : 1)
                .opacity(brush == nil || isOn ? 1 : 0.45)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
        .accessibilityHint("Tocca i giorni per assegnare")
        .accessibilityAddTraits(isOn ? .isSelected : [])
    }
}

enum Brush: Equatable {
    case template(ShiftTemplate)
    case eraser
}

struct DaySelection: Identifiable {
    let date: Date
    var id: Date { date }
}

// MARK: - Intestazione giorni

private struct WeekdayHeader: View {
    private static let symbols: [String] = {
        let cal = Calendar.app
        let s = cal.veryShortStandaloneWeekdaySymbols
        let shift = cal.firstWeekday - 1
        return Array(s[shift...] + s[..<shift]).map { $0.uppercased() }
    }()

    var body: some View {
        HStack(spacing: 5) {
            ForEach(Array(Self.symbols.enumerated()), id: \.offset) { index, s in
                Text(s)
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(index >= 5 ? .tertiary : .secondary)
                    .frame(maxWidth: .infinity)
            }
        }
    }
}

// MARK: - Griglia del mese

/// Carica solo i turni del mese visibile: un tocco col pennello ridisegna solo questa griglia.
private struct MonthGrid: View {
    let month: Date
    let height: CGFloat
    let onTap: (Date, ShiftEntry?) -> Void

    @Query private var entries: [ShiftEntry]

    private static let spacing: CGFloat = 6
    private static let columns = Array(repeating: GridItem(.flexible(), spacing: 5), count: 7)

    init(month: Date, height: CGFloat, onTap: @escaping (Date, ShiftEntry?) -> Void) {
        self.month = month
        self.height = height
        self.onTap = onTap
        let interval = month.monthInterval
        let start = interval.start, end = interval.end
        _entries = Query(filter: #Predicate<ShiftEntry> { $0.date >= start && $0.date < end })
    }

    var body: some View {
        let byDay = Dictionary(entries.map { ($0.date, $0) }, uniquingKeysWith: { a, _ in a })
        let days = MonthLayout.days(for: month)
        let rows = max(1, days.count / 7)
        let cellHeight = max(56, (height - Self.spacing * CGFloat(rows - 1)) / CGFloat(rows))
        let today = Date.now.startOfDay

        LazyVGrid(columns: Self.columns, spacing: Self.spacing) {
            ForEach(days.indices, id: \.self) { i in
                if let day = days[i] {
                    let entry = byDay[day.date]
                    DayCell(day: day, isToday: day.date == today, entry: entry, height: cellHeight)
                        .contentShape(Rectangle())
                        .onTapGesture { onTap(day.date, entry) }
                } else {
                    Color.clear.frame(height: cellHeight)
                }
            }
        }
        // Celle ad altezza fissa: oltre xxxLarge il testo non ci starebbe più.
        .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
    }
}

/// Dati di un giorno del calendario calcolati una sola volta per mese.
struct CalendarDay {
    let date: Date
    let number: String
    let isWeekend: Bool
    let label: String
}

@MainActor
enum MonthLayout {
    private static var cache: [Date: [CalendarDay?]] = [:]

    static func days(for month: Date) -> [CalendarDay?] {
        let start = month.monthInterval.start
        if let cached = cache[start] { return cached }

        let cal = Calendar.app
        guard let range = cal.range(of: .day, in: .month, for: start) else { return [] }
        let offset = (cal.component(.weekday, from: start) - cal.firstWeekday + 7) % 7
        var days: [CalendarDay?] = Array(repeating: nil, count: offset)
        for d in range {
            let date = start.adding(days: d - 1)
            days.append(CalendarDay(date: date, number: "\(d)", isWeekend: cal.isDateInWeekend(date),
                                    label: date.longDay))
        }
        while days.count % 7 != 0 { days.append(nil) }

        if cache.count > 24 { cache.removeAll() }
        cache[start] = days
        return days
    }
}

// MARK: - Cella

struct DayCell: View {
    let day: CalendarDay
    let isToday: Bool
    let entry: ShiftEntry?
    var height: CGFloat = 80

    /// Il cerchio di "oggi" cresce con la dimensione del testo.
    @ScaledMetric(relativeTo: .title2) private var circle: CGFloat = 38

    var body: some View {
        let template = entry?.template
        let shape = RoundedRectangle(cornerRadius: 12, style: .continuous)

        VStack(spacing: 0) {
            VStack(spacing: 0) {
                Text(day.number)
                    .font(.system(.title2, design: .rounded, weight: isToday ? .bold : .semibold))
                    .monospacedDigit()
                    .foregroundStyle(isToday ? Color.white : (day.isWeekend ? Color.secondary : Color.primary))
                    .frame(width: circle, height: circle)
                    .background { if isToday { Circle().fill(.tint) } }

                // Ore di straordinario subito sotto al numero.
                if let ot = entry?.overtimeMinutes, ot > 0 {
                    Text(ShiftMath.compactOvertime(ot))
                        .font(.system(.caption, design: .rounded, weight: .bold))
                        .foregroundStyle(Style.overtime)
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                        .padding(.horizontal, 2)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)

            if let t = template {
                // Barra del turno: forma la base del riquadro.
                Text(t.shortLabel)
                    .font(.caption.weight(.heavy))
                    .foregroundStyle(t.isDayOff ? t.color : t.onColor)
                    .frame(maxWidth: .infinity)
                    .frame(height: 22)
                    .background(t.isDayOff ? AnyShapeStyle(t.color.opacity(0.22)) : AnyShapeStyle(t.color.gradient))
                    .transition(.move(edge: .bottom).combined(with: .opacity))
            }
        }
        .frame(height: height)
        .background {
            if let t = template { shape.fill(t.color.opacity(0.07)) }
        }
        .clipShape(shape)
        .overlay {
            // Bordo dello stesso colore che parte dalla barra e racchiude il numero.
            if let t = template {
                shape.strokeBorder(t.color.opacity(t.isDayOff ? 0.45 : 1), lineWidth: 1.5)
            }
        }
        .overlay(alignment: .topTrailing) {
            if entry?.hasNote == true {
                Circle().fill(Color.secondary).frame(width: 6, height: 6)
                    .padding(6)
            }
        }
        .animation(.snappy(duration: 0.2), value: template?.persistentModelID)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(accessibilityText)
        .accessibilityAddTraits(.isButton)
    }

    private var accessibilityText: String {
        var text = "\(day.label), \(entry?.template?.name ?? "nessun turno")"
        if let ot = entry?.overtimeMinutes, ot > 0 { text += ", straordinario \(ShiftMath.durationText(ot))" }
        if entry?.hasNote == true { text += ", con nota" }
        return text
    }
}
