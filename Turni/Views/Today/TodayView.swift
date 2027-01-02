import Combine
import SwiftData
import SwiftUI
import UserNotifications

struct TodayView: View {
    var openCalendar: () -> Void = {}

    @Environment(\.scenePhase) private var scenePhase
    @State private var today = Date.now.startOfDay

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                // Intestazione fissa: non scorre con la pagina.
                PageHeader(subtitle: today.longDay.capitalized(with: .it))

                TodayContent(today: today, openCalendar: openCalendar)
                    .id(today)
                    .scrollsBelowTitle()
            }
            .background(Color(.systemGroupedBackground))
            .toolbar(.hidden, for: .navigationBar)
        }
        // Aggiorna la schermata a mezzanotte o quando l'app torna in primo piano.
        .onReceive(NotificationCenter.default.publisher(for: .NSCalendarDayChanged)) { _ in
            today = Date.now.startOfDay
        }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active { today = Date.now.startOfDay }
        }
    }
}

/// Carica solo i giorni che servono (ieri → fine mese/settimana/prossimi 7 giorni).
private struct TodayContent: View {
    let today: Date
    let openCalendar: () -> Void

    @Query private var entries: [ShiftEntry]

    init(today: Date, openCalendar: @escaping () -> Void) {
        self.today = today
        self.openCalendar = openCalendar
        let start = min(today.adding(days: -1), today.weekInterval.start, today.monthInterval.start)
        let end = max(today.adding(days: 8), today.weekInterval.end, today.monthInterval.end)
        _entries = Query(filter: #Predicate<ShiftEntry> { $0.date >= start && $0.date < end })
    }

    var body: some View {
        let byDay = Dictionary(entries.map { ($0.date, $0) }, uniquingKeysWith: { a, _ in a })

        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                // Avviso della build TestFlight in scadenza.
                if let beta = BetaExpiry.current, beta.isExpiring(at: today) {
                    BetaExpiryCard(beta: beta, today: today)
                }

                // Solo la scheda principale si aggiorna col passare dei minuti.
                TimelineView(.everyMinute) { timeline in
                    if let hero = heroEntry(byDay: byDay, now: timeline.date) {
                        ShiftHeroCard(entry: hero.entry, label: hero.label, now: timeline.date)
                    } else {
                        EmptyHeroCard(action: openCalendar)
                    }
                }

                if AlarmCenter.shared.settings.isEnabled, let wake = AlarmCenter.shared.next {
                    NextAlarmRow(wake: wake, today: today)
                }

                HStack(alignment: .top, spacing: 12) {
                    StatTile(title: "Settimana",
                             value: ShiftMath.hoursText(workedMinutes(in: today.weekInterval)),
                             unit: "h", symbol: "calendar.day.timeline.left", tint: Style.ordinary)
                    StatTile(title: "Mese",
                             value: ShiftMath.hoursText(workedMinutes(in: today.monthInterval)),
                             unit: "h", symbol: "calendar", tint: Style.ordinary)
                }

                VStack(alignment: .leading, spacing: 12) {
                    Text("Prossimi giorni")
                        .font(.title3.weight(.bold))
                        .accessibilityAddTraits(.isHeader)
                    VStack(spacing: 0) {
                        ForEach(1...7, id: \.self) { offset in
                            let day = today.adding(days: offset)
                            UpcomingRow(day: day, entry: byDay[day])
                            if offset < 7 { Divider().padding(.leading, 64) }
                        }
                    }
                    .cardBackground()
                }
            }
            .padding(.horizontal, 20)
            .padding(.top, 16)   // spazio per l'ombra della scheda, che non va tagliata
            .padding(.bottom, 24)
        }
    }

    /// Se un turno notturno di ieri è ancora in corso, mostra quello; altrimenti il turno di oggi.
    private func heroEntry(byDay: [Date: ShiftEntry], now: Date) -> (entry: ShiftEntry, label: String)? {
        let today = now.startOfDay
        if let y = byDay[today.adding(days: -1)], let s = y.startDate, let e = y.endDate, s <= now, now < e {
            return (y, "In corso")
        }
        if let t = byDay[today], t.template != nil {
            return (t, "Oggi")
        }
        return nil
    }

    private func workedMinutes(in interval: DateInterval) -> Int {
        entries.lazy
            .filter { $0.date >= interval.start && $0.date < interval.end }
            .reduce(0) { $0 + $1.totalWorkedMinutes }
    }
}

// MARK: - Scadenza beta

/// Avvisa che la build TestFlight sta per scadere e propone le notifiche di promemoria.
private struct BetaExpiryCard: View {
    let beta: BetaExpiry
    let today: Date

    @Environment(\.openURL) private var openURL
    @Environment(\.scenePhase) private var scenePhase
    @State private var status: UNAuthorizationStatus?

    private var title: String {
        beta.daysLeft(at: today) > 0
            ? "Questa versione scade il \(beta.dayText)"
            : "Questa versione sta per scadere"
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Label {
                Text(title)
            } icon: {
                Image(systemName: "exclamationmark.triangle.fill")
                    .foregroundStyle(.orange)
            }
            .font(.headline)

            Text("Apri TestFlight e tocca Aggiorna. Dopo la scadenza Turni non si apre e la sveglia potrebbe non suonare. Non eliminare l'app: perderesti i dati.")
                .font(.subheadline)
                .foregroundStyle(.secondary)

            Button("Apri TestFlight") { openURL(AppLinks.testFlight) }
                .buttonStyle(.borderedProminent)
                .frame(minHeight: 44)

            if status == .notDetermined {
                Button("Avvisami con una notifica") {
                    Task {
                        await ChallengeNotification.requestAuthorization()
                        await BetaExpiry.refreshReminders()
                        await loadStatus()
                    }
                }
                .frame(minHeight: 44)
            } else if status == .denied {
                Button("Consenti le notifiche in Impostazioni") {
                    if let url = URL(string: UIApplication.openNotificationSettingsURLString) { openURL(url) }
                }
                .frame(minHeight: 44)
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .cardBackground()
        .task(id: scenePhase) { await loadStatus() }
    }

    private func loadStatus() async {
        let settings = await UNUserNotificationCenter.current().notificationSettings()
        status = settings.authorizationStatus
    }
}

// MARK: - Hero

private struct ShiftHeroCard: View {
    let entry: ShiftEntry
    let label: String
    let now: Date

    var body: some View {
        let template = entry.template!
        VStack(alignment: .leading, spacing: 6) {
            Text(label.uppercased())
                .font(.caption.weight(.bold))
                .tracking(1.2)
                .opacity(0.8)

            Text(template.name)
                .font(.system(.largeTitle, design: .rounded, weight: .bold))

            Text(template.timeRange)
                .font(.title3.weight(.medium))
                .monospacedDigit()
                .opacity(0.9)

            Spacer(minLength: 16)

            status(template: template)
        }
        .foregroundStyle(template.onColor)
        .padding(24)
        .frame(maxWidth: .infinity, minHeight: 210, alignment: .leading)
        // Ombra disegnata dalla forma stessa: niente passaggio fuori schermo a ogni frame di scorrimento.
        .background(template.color.gradient.shadow(.drop(color: template.color.opacity(0.25), radius: 16, y: 8)),
                    in: RoundedRectangle(cornerRadius: 28, style: .continuous))
        .overlay(alignment: .topTrailing) {
            Image(systemName: symbol(for: template))
                .font(.largeTitle.weight(.semibold))
                .accessibilityHidden(true)
                .foregroundStyle(template.onColor.opacity(0.35))
                .padding(24)
        }
        .accessibilityElement(children: .combine)
    }

    @ViewBuilder
    private func status(template: ShiftTemplate) -> some View {
        if template.isDayOff {
            statusLabel("Goditi la giornata", symbol: "leaf.fill")
        } else if let start = entry.startDate, let end = entry.endDate {
            if now < start {
                statusLabel("Inizia tra \(Self.relative(from: now, to: start))", symbol: "clock.fill")
            } else if now < end {
                VStack(alignment: .leading, spacing: 8) {
                    statusLabel("Termina alle \(ShiftMath.clock(template.endMinutes)) · mancano \(Self.relative(from: now, to: end))",
                                symbol: "timer")
                    ProgressView(value: now.timeIntervalSince(start), total: end.timeIntervalSince(start))
                        .tint(template.onColor)
                }
            } else {
                statusLabel("Turno terminato · \(ShiftMath.durationText(template.workedMinutes))",
                            symbol: "checkmark.circle.fill")
            }
        }
    }

    private func statusLabel(_ text: String, symbol: String) -> some View {
        Label(text, systemImage: symbol)
            .font(.subheadline.weight(.semibold))
            .padding(.horizontal, 12)
            .padding(.vertical, 7)
            .background(.primary.opacity(0.15), in: Capsule())
    }

    private func symbol(for template: ShiftTemplate) -> String {
        if template.isDayOff { return "sun.horizon.fill" }
        switch template.startMinutes {
        case 4 * 60..<12 * 60: return "sunrise.fill"
        case 12 * 60..<19 * 60: return "sun.max.fill"
        default: return "moon.stars.fill"
        }
    }

    static func relative(from a: Date, to b: Date) -> String {
        let minutes = max(1, Int(b.timeIntervalSince(a) / 60))
        return ShiftMath.durationText(minutes)
    }
}

private struct NextAlarmRow: View {
    let wake: Wake
    let today: Date

    private var dayText: String {
        switch wake.fireDate.startOfDay {
        case today: "oggi"
        case today.adding(days: 1): "domani"
        default: wake.fireDate.longDay
        }
    }

    var body: some View {
        Label("Sveglia \(dayText) alle \(wake.fireDate.clockText)", systemImage: "alarm.fill")
            .font(.subheadline.weight(.semibold))
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .cardBackground()
    }
}

private struct EmptyHeroCard: View {
    let action: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Image(systemName: "calendar.badge.plus")
                .font(.largeTitle.weight(.semibold))
                .foregroundStyle(.tint)
            Text("Nessun turno oggi")
                .font(.title2.weight(.bold))
            Text("Pianifica le prossime settimane dal calendario.")
                .font(.subheadline)
                .foregroundStyle(.secondary)
            Button("Apri calendario", action: action)
                .buttonStyle(.borderedProminent)
                .buttonBorderShape(.capsule)
                .controlSize(.large)
                .padding(.top, 4)
        }
        .padding(24)
        .frame(maxWidth: .infinity, alignment: .leading)
        .cardBackground(radius: 28)
    }
}

// MARK: - Riga giorno

private struct UpcomingRow: View {
    let day: Date
    let entry: ShiftEntry?

    var body: some View {
        HStack(spacing: 14) {
            VStack(spacing: 0) {
                Text(day.formatted(.dateTime.weekday(.abbreviated).locale(.it)).uppercased())
                    .font(.caption2.weight(.bold))
                    .foregroundStyle(day.isWeekend ? .tertiary : .secondary)
                Text(day.formatted(.dateTime.day()))
                    .font(.system(.title3, design: .rounded, weight: .semibold))
            }
            .frame(minWidth: 36)

            if let template = entry?.template {
                ShiftBadge(template: template, size: 32)
                VStack(alignment: .leading, spacing: 1) {
                    Text(template.name).font(.body.weight(.medium))
                    Text(template.timeRange).font(.caption).foregroundStyle(.secondary).monospacedDigit()
                }
            } else {
                Text("Nessun turno")
                    .foregroundStyle(.tertiary)
            }

            Spacer()

            if let ot = entry?.overtimeMinutes, ot > 0 {
                Text(ShiftMath.overtimeText(ot))
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(Style.overtime)
            }

            if entry?.hasNote == true {
                Image(systemName: "note.text")
                    .foregroundStyle(.secondary)
                    .font(.footnote)
                    .accessibilityLabel("Con nota")
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .frame(minHeight: 44)
        .accessibilityElement(children: .combine)
    }
}
