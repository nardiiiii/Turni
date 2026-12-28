import SwiftUI

// MARK: - Stile
//
// Regole seguite (Apple HIG):
// - Liquid Glass solo sul livello funzionale (barre, controlli fluttuanti), mai sul contenuto.
// - Contenuto su superfici opache di sistema (secondarySystemGroupedBackground).
// - Testo con stili Dynamic Type; un colore = un significato (blu ordinarie, rosso straordinari).

enum Style {
    /// Raggio delle schede di contenuto.
    static let cardRadius: CGFloat = 22
    /// Raggio degli elementi annidati nelle schede (concentrico: 22 − 8 di margine).
    static let innerRadius: CGFloat = 14
    static let ordinary = Color.blue
    static let overtime = Color.red
}

extension View {
    /// Superficie opaca per il livello del contenuto.
    func cardBackground(radius: CGFloat = Style.cardRadius) -> some View {
        background(Color(.secondarySystemGroupedBackground),
                   in: RoundedRectangle(cornerRadius: radius, style: .continuous))
    }

    /// Liquid Glass per un controllo fluttuante, con alternativa opaca se "Riduci trasparenza" è attivo.
    func functionalGlass<S: Shape>(in shape: S) -> some View {
        modifier(FunctionalGlass(shape: shape))
    }
}

private struct FunctionalGlass<S: Shape>: ViewModifier {
    let shape: S
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

    func body(content: Content) -> some View {
        if reduceTransparency {
            content
                .background(Color(.secondarySystemBackground), in: shape)
                .overlay { shape.stroke(Color(.separator), lineWidth: 0.5) }
        } else {
            content.glassEffect(.regular, in: shape)
        }
    }
}

// MARK: - Titolo fisso

extension View {
    /// Barra del titolo trasparente: niente fascia scura dietro al titolo.
    func clearTitleBar() -> some View {
        toolbarBackgroundVisibility(.hidden, for: .navigationBar)
    }

    /// Il contenuto che scorre si ferma sotto al titolo invece di passarci dietro.
    /// In basso resta libero di scorrere sotto la barra delle schede.
    func scrollsBelowTitle() -> some View {
        scrollEdgeEffectHidden(true, for: .top)
            .mask {
                Rectangle()
                    .padding(.bottom, -400)
                    .ignoresSafeArea(edges: .bottom)
            }
    }
}

// MARK: - Badge

/// Pastiglia colorata con l'abbreviazione del turno.
struct ShiftBadge: View {
    let template: ShiftTemplate
    var size: CGFloat = 36

    var body: some View {
        Text(template.shortLabel)
            .font(.system(size: size * 0.42, weight: .bold, design: .rounded))
            .foregroundStyle(template.isDayOff ? template.color : template.onColor)
            .frame(width: size, height: size)
            .background(
                RoundedRectangle(cornerRadius: size * 0.3, style: .continuous)
                    .fill(template.isDayOff ? AnyShapeStyle(template.color.opacity(0.18))
                                            : AnyShapeStyle(template.color.gradient))
            )
            .accessibilityLabel(template.name)
    }
}

// MARK: - Navigazione tra i mesi

/// Mesi sfogliabili a pagine con lo scorrimento nativo (segue il dito, 120 Hz).
/// Le pagine vicine vengono preparate mentre scorri, così il cambio mese non scatta.
struct MonthPager<Page: View>: View {
    @Binding var month: Date
    @ViewBuilder let page: (Date) -> Page

    /// Dieci anni avanti e indietro rispetto a oggi.
    private static var range: ClosedRange<Int> { -120...120 }
    private let base = Date.now.monthInterval.start
    @State private var position: Int?

    var body: some View {
        ScrollView(.horizontal) {
            LazyHStack(spacing: 0) {
                ForEach(Self.range, id: \.self) { offset in
                    page(base.adding(months: offset))
                        .containerRelativeFrame(.horizontal)
                }
            }
            .scrollTargetLayout()
        }
        .scrollTargetBehavior(.paging)
        .scrollIndicators(.hidden)
        .scrollPosition(id: $position)
        .onAppear { position = offset(of: month) }
        .onChange(of: position) {
            guard let position else { return }
            let m = base.adding(months: position)
            if m != month { month = m }
        }
        .onChange(of: month) {
            let target = offset(of: month)
            if target != position { withAnimation(.snappy) { position = target } }
        }
    }

    private func offset(of date: Date) -> Int {
        let months = Calendar.app.dateComponents([.month], from: base, to: date.monthInterval.start).month ?? 0
        return min(max(months, Self.range.lowerBound), Self.range.upperBound)
    }
}

/// Torna al mese in corso quando cambia `trigger` (secondo tocco sulla scheda).
private struct ReturnToCurrentMonth: ViewModifier {
    @Binding var month: Date
    let trigger: Int

    func body(content: Content) -> some View {
        content.onChange(of: trigger) {
            month = Date.now.monthInterval.start
        }
    }
}

extension View {
    func returnToCurrentMonth(month: Binding<Date>, on trigger: Int) -> some View {
        modifier(ReturnToCurrentMonth(month: month, trigger: trigger))
    }
}

extension Date {
    /// "Dicembre 2026"
    var monthTitleCapitalized: String { monthTitle.capitalized(with: .it) }
}

// MARK: - Riquadro statistico

/// Riquadro con un valore. Cresce col testo (Dynamic Type) invece di tagliarlo.
struct StatTile: View {
    let title: String
    let value: String
    var unit: String = ""
    var symbol: String
    var tint: Color = .accentColor
    /// Valore di riferimento mostrato come "/21" accanto al numero.
    var outOf: Int? = nil

    @ScaledMetric(relativeTo: .title) private var minHeight: CGFloat = 70

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Label(title, systemImage: symbol)
                .font(.subheadline.weight(.medium))
                .foregroundStyle(tint)
                .lineLimit(2)
            Spacer(minLength: 6)
            // Numeri grandi, unità piccole: "4 h 15 min" pesa come "24".
            HStack(alignment: .firstTextBaseline, spacing: 3) {
                ForEach(Array(tokens.enumerated()), id: \.offset) { _, token in
                    if token.isNumber {
                        Text(token.text)
                            .font(.system(.title, design: .rounded, weight: .bold))
                            .contentTransition(.numericText())
                    } else {
                        Text(token.text)
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(.secondary)
                            .padding(.trailing, 3)
                    }
                }
                if let outOf {
                    // Come gli anelli di Fitness: valore grande, obiettivo più piccolo e secondario.
                    Text("/\(outOf)")
                        .font(.system(.title3, design: .rounded, weight: .semibold))
                        .foregroundStyle(.secondary)
                        .monospacedDigit()
                }
            }
            .lineLimit(1)
            .minimumScaleFactor(0.6)
        }
        .frame(maxWidth: .infinity, minHeight: minHeight, maxHeight: .infinity, alignment: .topLeading)
        .padding(16)
        .cardBackground()
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(title): \(value) \(unit)" + (outOf.map { " su \($0)" } ?? ""))
    }

    private var tokens: [(text: String, isNumber: Bool)] {
        let parts = (value + (unit.isEmpty ? "" : " " + unit)).split(separator: " ").map(String.init)
        return parts.map { part in
            (part, part.first.map { $0.isNumber || $0 == "—" } ?? false)
        }
    }
}

// MARK: - Riquadro turno selezionabile

/// Riquadro selezionabile di un modello di turno (usato nei fogli).
struct TemplateTile: View {
    let template: ShiftTemplate
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 12) {
                ShiftBadge(template: template, size: 34)
                VStack(alignment: .leading, spacing: 2) {
                    Text(template.name).font(.subheadline.weight(.semibold)).foregroundStyle(.primary)
                    Text(template.timeRange).font(.caption).foregroundStyle(.secondary).monospacedDigit()
                }
                Spacer(minLength: 0)
            }
            .padding(12)
            .frame(maxWidth: .infinity, minHeight: 44)
            .cardBackground(radius: Style.innerRadius + 2)
            .overlay {
                RoundedRectangle(cornerRadius: Style.innerRadius + 2, style: .continuous)
                    .strokeBorder(isSelected ? template.color : .clear, lineWidth: 2.5)
            }
            // Spunta nell'angolo: la selezione non si affida solo al colore del bordo.
            .overlay(alignment: .topTrailing) {
                if isSelected {
                    Image(systemName: "checkmark.circle.fill")
                        .font(.subheadline)
                        .foregroundStyle(template.color)
                        .padding(7)
                        .transition(.scale.combined(with: .opacity))
                }
            }
        }
        .buttonStyle(.plain)
        .sensoryFeedback(.selection, trigger: isSelected)
        .accessibilityLabel("\(template.name), \(template.timeRange)")
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}
