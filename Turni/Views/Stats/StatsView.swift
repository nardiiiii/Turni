import SwiftData
import SwiftUI

/// Sezioni del riepilogo, riordinabili dall'utente.
enum StatsSection: String, CaseIterable, Identifiable {
    case total, tiles, weeks, overtime, types

    var id: String { rawValue }

    var title: String {
        switch self {
        case .total: "Ore lavorate"
        case .tiles: "Dati del mese"
        case .weeks: "Ore per settimana"
        case .overtime: "Straordinari"
        case .types: "Turni del mese"
        }
    }

    var symbol: String {
        switch self {
        case .total: "clock.fill"
        case .tiles: "square.grid.2x2.fill"
        case .weeks: "chart.bar.fill"
        case .overtime: "plus.circle.fill"
        case .types: "list.bullet"
        }
    }

    /// Ordine salvato come "total,tiles,…"; le sezioni mancanti vanno in fondo.
    static func order(from raw: String) -> [StatsSection] {
        var result = raw.split(separator: ",").compactMap { StatsSection(rawValue: String($0)) }
        result = result.reduce(into: []) { if !$0.contains($1) { $0.append($1) } }
        for s in allCases where !result.contains(s) { result.append(s) }
        return result
    }

    static func raw(from order: [StatsSection]) -> String {
        order.map(\.rawValue).joined(separator: ",")
    }
}

struct StatsView: View {
    var reselect = 0

    @State private var month = Date.now.monthInterval.start
    @State private var showOrder = false
    @AppStorage("statsSectionOrder") private var orderRaw = ""

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                // Intestazione fissa: non scorre con la pagina.
                PageHeader(subtitle: month.monthTitleCapitalized)

                MonthPager(month: $month) { m in
                    ScrollView {
                        VStack(spacing: 24) {
                            StatsMonthContent(month: m, order: StatsSection.order(from: orderRaw))

                            // In fondo alla pagina, come "Modifica" nel Riepilogo di Salute.
                            // Sta nel contenuto: pulsante standard, niente Liquid Glass.
                            Button("Modifica") { showOrder = true }
                                .buttonStyle(.bordered)
                                .buttonBorderShape(.capsule)
                                .controlSize(.large)
                                .accessibilityHint("Scegli l'ordine delle sezioni")
                        }
                        .padding(.horizontal, 20)
                        .padding(.top, 8)
                        .padding(.bottom, 24)
                    }
                    .scrollEdgeEffectHidden(true, for: .top)
                }
                .scrollsBelowTitle()
            }
            .returnToCurrentMonth(month: $month, on: reselect)
            .background(Color(.systemGroupedBackground))
            .toolbar(.hidden, for: .navigationBar)
            .sheet(isPresented: $showOrder) {
                SectionOrderSheet(orderRaw: $orderRaw)
            }
        }
    }
}

/// Titolo della pagina (mese o data) centrato in alto, uguale a quello del Calendario.
/// È una vista normale fuori dallo scorrimento: resta fermo e non ha barre o cornici dietro.
struct PageHeader: View {
    let subtitle: String

    var body: some View {
        Text(subtitle)
            .font(.headline)
            .contentTransition(.numericText())
            .animation(.snappy, value: subtitle)
            .lineLimit(1)
            .frame(maxWidth: .infinity, minHeight: 44)
            .accessibilityAddTraits(.isHeader)
    }
}

// MARK: - Ordine sezioni

private struct SectionOrderSheet: View {
    @Binding var orderRaw: String
    @Environment(\.dismiss) private var dismiss
    @State private var order: [StatsSection] = []

    var body: some View {
        NavigationStack {
            List {
                Section {
                    ForEach(order) { s in
                        Label(s.title, systemImage: s.symbol)
                    }
                    .onMove { from, to in
                        order.move(fromOffsets: from, toOffset: to)
                        orderRaw = StatsSection.raw(from: order)
                    }
                } footer: {
                    Text("Trascina le sezioni per scegliere in che ordine vederle.")
                }

                Section {
                    Button("Ripristina ordine predefinito") {
                        withAnimation { order = StatsSection.allCases }
                        orderRaw = ""
                    }
                }
            }
            .environment(\.editMode, .constant(.active))
            .navigationTitle("Ordina sezioni")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(role: .close) { dismiss() }
                }
            }
            .onAppear { order = StatsSection.order(from: orderRaw) }
        }
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
        .scrollIndicators(.hidden)
    }
}

// MARK: - Contenuto del mese

/// Statistiche di un mese: carica solo i turni di quel mese.
private struct StatsMonthContent: View {
    let month: Date
    let order: [StatsSection]

    @Query private var entries: [ShiftEntry]
    @Query(sort: \ShiftTemplate.sortOrder) private var templates: [ShiftTemplate]
    @AppStorage("statsOvertimeExpanded") private var overtimeExpanded = false
    @AppStorage("statsWeeksExpanded") private var weeksExpanded = false
    @AppStorage("statsTypesExpanded") private var typesExpanded = false

    init(month: Date, order: [StatsSection]) {
        self.month = month
        self.order = order
        let interval = month.monthInterval
        let start = interval.start, end = interval.end
        _entries = Query(filter: #Predicate<ShiftEntry> { $0.date >= start && $0.date < end })
    }

    private static let ordinaryLabel = "Ordinarie"
    private static let overtimeLabel = "Straordinari"
    private static let ordinaryColor = Style.ordinary
    private static let overtimeColor = Style.overtime

    private struct Summary {
        var ordinary = 0
        var overtime = 0
        var workDays = 0
        var restDays = 0
        var overtimeDays: [ShiftEntry] = []
        var total: Int { ordinary + overtime }
    }

    struct WeekBar: Identifiable {
        let label: String
        let ordinary: Int
        let overtime: Int
        let isCurrent: Bool
        var total: Int { ordinary + overtime }
        var id: String { label }
    }

    var body: some View {
        let s = summary()

        VStack(alignment: .leading, spacing: 16) {
            // Tutte le sezioni anche nei mesi senza turni: valori a zero, mai una pagina bianca.
            ForEach(order) { section in
                switch section {
                case .total: totalCard(s)
                case .tiles: tiles(s)
                case .weeks: weeksCard()
                case .overtime: overtimeCard(s)
                case .types: shiftTypesCard()
                }
            }
        }
    }

    private func summary() -> Summary {
        var s = Summary()
        for e in entries {
            if let t = e.template {
                if t.isDayOff { s.restDays += 1 } else {
                    s.workDays += 1
                    s.ordinary += t.workedMinutes
                }
            }
            if e.hasOvertime {
                s.overtime += e.overtimeMinutes
                s.overtimeDays.append(e)
            }
        }
        s.overtimeDays.sort { $0.date < $1.date }
        return s
    }

    // MARK: Totale

    private func totalCard(_ s: Summary) -> some View {
        card {
            Text("Ore lavorate a \(month.formatted(.dateTime.month(.wide).locale(.it)))")
                .font(.subheadline.weight(.medium))
                .foregroundStyle(.secondary)

            Text(ShiftMath.durationText(s.total))
                .font(.system(.largeTitle, design: .rounded, weight: .bold))
                .contentTransition(.numericText())

            GeometryReader { geo in
                let fraction = s.total > 0 ? CGFloat(s.overtime) / CGFloat(s.total) : 0
                HStack(spacing: 3) {
                    // Mese vuoto: binario grigio invece di una barra blu piena.
                    Capsule().fill(s.total > 0 ? AnyShapeStyle(Self.ordinaryColor.gradient) : AnyShapeStyle(.fill.tertiary))
                    if s.overtime > 0 {
                        Capsule().fill(Self.overtimeColor.gradient)
                            .frame(width: max(8, geo.size.width * fraction))
                    }
                }
            }
            .frame(height: 10)

            HStack(spacing: 20) {
                legendValue(Self.ordinaryLabel, value: ShiftMath.durationText(s.ordinary), color: Self.ordinaryColor)
                legendValue(Self.overtimeLabel, value: ShiftMath.durationText(s.overtime), color: Self.overtimeColor)
            }
        }
    }

    private func legendValue(_ title: String, value: String, color: Color) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack(spacing: 6) {
                Circle().fill(color).frame(width: 8, height: 8)
                Text(title).font(.caption).foregroundStyle(.secondary)
            }
            Text(value).font(.subheadline.weight(.semibold)).monospacedDigit()
        }
    }

    // MARK: Riquadri

    private func tiles(_ s: Summary) -> some View {
        // Grid: le celle di una riga hanno la stessa altezza anche con testo grande.
        Grid(horizontalSpacing: 12, verticalSpacing: 12) {
            GridRow {
                StatTile(title: "Giorni lavorati", value: "\(s.workDays)", symbol: "briefcase.fill", tint: .orange,
                         outOf: calendarDays.weekdays)
                StatTile(title: "Giorni di riposo", value: "\(s.restDays)", symbol: "leaf.fill", tint: .green,
                         outOf: calendarDays.weekend)
            }
            GridRow {
                StatTile(title: "Straordinari", value: ShiftMath.durationText(s.overtime),
                         symbol: "plus.circle.fill", tint: Self.overtimeColor)
                StatTile(title: "Media per turno",
                         value: s.workDays > 0 ? ShiftMath.durationText(s.total / s.workDays) : "—",
                         symbol: "divide.circle.fill", tint: Self.ordinaryColor)
            }
        }
    }

    /// Giorni di riferimento del mese: lunedì–venerdì lavorativi; sabati, domeniche e festività di riposo.
    private var calendarDays: (weekdays: Int, weekend: Int) {
        let cal = Calendar.app
        let count = cal.range(of: .day, in: .month, for: month)?.count ?? 0
        let start = month.monthInterval.start
        let rest = (0..<count).filter { offset in
            let day = start.adding(days: offset)
            return cal.isDateInWeekend(day) || Holidays.isHoliday(day, calendar: cal)
        }.count
        return (count - rest, rest)
    }

    // MARK: Settimane

    private func weeksCard() -> some View {
        let weeks = weekBars()
        let maxTotal = max(1, weeks.map(\.total).max() ?? 1)
        let current = weeks.first(where: \.isCurrent)

        return card {
            collapsibleHeader(
                title: "Ore settimana", symbol: "chart.bar.fill", tint: Self.ordinaryColor,
                value: ShiftMath.durationText(current?.total ?? weeks.reduce(0) { $0 + $1.total } / max(1, weeks.count)),
                isExpanded: $weeksExpanded, canExpand: true,
                hint: "Mostra le ore di ogni settimana")

            if weeksExpanded {
                VStack(spacing: 16) {
                    ForEach(weeks) { w in
                        WeekRow(week: w, maxTotal: maxTotal,
                                ordinaryColor: Self.ordinaryColor, overtimeColor: Self.overtimeColor)
                    }
                }
                .transition(.opacity.combined(with: .move(edge: .top)))
            }
        }
        .clipped()
    }

    private func weekBars() -> [WeekBar] {
        let interval = month.monthInterval
        let cal = Calendar.app
        let monthName = month.formatted(.dateTime.month(.abbreviated).locale(.it))
        let today = Date.now.startOfDay
        var result: [WeekBar] = []
        var start = interval.start
        while start < interval.end {
            let end = min(start.weekInterval.end, interval.end)
            var ordinary = 0, overtime = 0
            for e in entries where e.date >= start && e.date < end {
                ordinary += e.template?.workedMinutes ?? 0
                overtime += e.overtimeMinutes
            }
            let first = cal.component(.day, from: start)
            let last = cal.component(.day, from: end.adding(days: -1))
            let days = first == last ? "\(first)" : "\(first) – \(last)"
            result.append(WeekBar(label: "\(days) \(monthName)", ordinary: ordinary, overtime: overtime,
                                  isCurrent: today >= start && today < end))
            start = end
        }
        return result
    }

    // MARK: Straordinari (comprimibile)

    private func overtimeCard(_ s: Summary) -> some View {
        let canExpand = !s.overtimeDays.isEmpty
        return card {
            collapsibleHeader(
                title: "Straordinari", symbol: "plus.circle.fill", tint: Self.overtimeColor,
                value: ShiftMath.durationText(s.overtime),
                isExpanded: $overtimeExpanded, canExpand: canExpand,
                hint: "Mostra tutti gli straordinari")

            if !canExpand {
                Text("Nessuno straordinario questo mese. Per aggiungerlo tocca un giorno nel calendario.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            } else if overtimeExpanded {
                VStack(spacing: 0) {
                    ForEach(s.overtimeDays) { e in
                        HStack(spacing: 12) {
                            if let t = e.template {
                                ShiftBadge(template: t, size: 26)
                            } else {
                                Image(systemName: "calendar")
                                    .frame(width: 26, height: 26)
                                    .foregroundStyle(.secondary)
                            }
                            Text(e.date.formatted(.dateTime.weekday(.wide).day().locale(.it)).capitalized(with: .it))
                                .font(.subheadline)
                            Spacer()
                            Text(ShiftMath.overtimeText(e.overtimeMinutes))
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(Self.overtimeColor)
                                .monospacedDigit()
                        }
                        .padding(.vertical, 8)
                        if e.id != s.overtimeDays.last?.id { Divider().padding(.leading, 38) }
                    }
                }
                .transition(.opacity.combined(with: .move(edge: .top)))
            }
        }
        .clipped()
    }

    // MARK: Tipi di turno

    private func shiftTypesCard() -> some View {
        let counts = templates.compactMap { t -> (ShiftTemplate, Int)? in
            let n = entries.filter { $0.template == t }.count
            return n > 0 ? (t, n) : nil
        }
        let maxCount = counts.map(\.1).max() ?? 1

        let shifts = counts.filter { !$0.0.isDayOff }.reduce(0) { $0 + $1.1 }

        return card {
            collapsibleHeader(
                title: "Turni del mese", symbol: "list.bullet", tint: .primary,
                value: "\(shifts) \(shifts == 1 ? "turno" : "turni")",
                isExpanded: $typesExpanded, canExpand: !counts.isEmpty,
                hint: "Mostra il dettaglio per tipo di turno")

            if counts.isEmpty {
                Text("Nessun turno pianificato. Toccali nel calendario per assegnarli.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            } else if typesExpanded {
                VStack(spacing: 14) {
                    ForEach(counts, id: \.0.persistentModelID) { t, n in
                        HStack(spacing: 12) {
                            ShiftBadge(template: t, size: 32)
                            VStack(alignment: .leading, spacing: 5) {
                                HStack(alignment: .firstTextBaseline) {
                                    Text(t.name).font(.subheadline.weight(.semibold))
                                    Spacer()
                                    Text(t.isDayOff ? "\(n) \(n == 1 ? "giorno" : "giorni")"
                                                    : "\(n) \(n == 1 ? "turno" : "turni") · \(ShiftMath.durationText(n * t.workedMinutes))")
                                        .font(.subheadline)
                                        .foregroundStyle(.secondary)
                                        .monospacedDigit()
                                }
                                GeometryReader { geo in
                                    Capsule().fill(.fill.tertiary)
                                        .overlay(alignment: .leading) {
                                            Capsule().fill(t.color.gradient)
                                                .frame(width: geo.size.width * CGFloat(n) / CGFloat(maxCount))
                                        }
                                }
                                .frame(height: 6)
                            }
                        }
                    }
                }
                .transition(.opacity.combined(with: .move(edge: .top)))
            }
        }
        .clipped()
    }

    // MARK: Intestazione comprimibile

    /// Intestazione toccabile di una sezione: titolo a sinistra, riepilogo e freccia a destra.
    private func collapsibleHeader(title: String, symbol: String, tint: Color,
                                   value: String,
                                   isExpanded: Binding<Bool>, canExpand: Bool,
                                   hint: String) -> some View {
        Button {
            guard canExpand else { return }
            withAnimation(.snappy) { isExpanded.wrappedValue.toggle() }
        } label: {
            HStack(spacing: 10) {
                Label(title, systemImage: symbol)
                    .font(.headline)
                    .foregroundStyle(tint)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                Spacer(minLength: 8)
                Text(value)
                    .font(.headline)
                    .monospacedDigit()
                    .lineLimit(1)
                    .fixedSize()
                    .layoutPriority(1)
                if canExpand {
                    Image(systemName: "chevron.down")
                        .font(.footnote.weight(.bold))
                        .foregroundStyle(.tertiary)
                        .rotationEffect(.degrees(isExpanded.wrappedValue ? 180 : 0))
                }
            }
            .frame(minHeight: 44)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .sensoryFeedback(.selection, trigger: isExpanded.wrappedValue)
        .accessibilityValue(canExpand ? (isExpanded.wrappedValue ? "Espanso" : "Compresso") : "")
        .accessibilityHint(canExpand ? (isExpanded.wrappedValue ? "Comprimi" : hint) : "")
    }

    private func card<Content: View>(@ViewBuilder _ content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 14, content: content)
            .padding(18)
            .frame(maxWidth: .infinity, alignment: .leading)
            .cardBackground()
    }
}

/// Una settimana: giorni e totale sopra, barra orizzontale (ordinarie + straordinario) sotto.
private struct WeekRow: View {
    let week: StatsMonthContent.WeekBar
    let maxTotal: Int
    let ordinaryColor: Color
    let overtimeColor: Color

    @State private var appeared = false

    var body: some View {
        VStack(alignment: .leading, spacing: 7) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text(week.label)
                    .font(.subheadline.weight(.medium))
                if week.isCurrent {
                    Text("Questa settimana")
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(ordinaryColor)
                        .padding(.horizontal, 7)
                        .padding(.vertical, 2)
                        .background(ordinaryColor.opacity(0.12), in: Capsule())
                }
                Spacer()
                Text(week.total > 0 ? ShiftMath.durationText(week.total) : "Nessun turno")
                    .font(.subheadline.weight(week.total > 0 ? .bold : .regular))
                    .foregroundStyle(week.total > 0 ? .primary : .tertiary)
                    .monospacedDigit()
            }

            GeometryReader { geo in
                let scale = appeared ? geo.size.width / CGFloat(maxTotal) : 0
                ZStack(alignment: .leading) {
                    Capsule().fill(.fill.tertiary)
                    HStack(spacing: 2) {
                        if week.ordinary > 0 {
                            Capsule().fill(ordinaryColor.gradient)
                                .frame(width: max(6, CGFloat(week.ordinary) * scale))
                        }
                        if week.overtime > 0 {
                            Capsule().fill(overtimeColor.gradient)
                                .frame(width: max(6, CGFloat(week.overtime) * scale))
                        }
                    }
                }
            }
            .frame(height: 12)

            if week.overtime > 0 {
                Text("di cui \(ShiftMath.overtimeText(week.overtime)) di straordinario")
                    .font(.caption)
                    .foregroundStyle(overtimeColor)
            }
        }
        .onAppear { withAnimation(.snappy(duration: 0.5)) { appeared = true } }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Settimana \(week.label): \(ShiftMath.durationText(week.total))"
                            + (week.overtime > 0 ? ", di cui \(ShiftMath.durationText(week.overtime)) di straordinario" : ""))
    }
}
