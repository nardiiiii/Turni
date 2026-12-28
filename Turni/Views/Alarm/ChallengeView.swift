import SwiftUI
import UIKit

/// Calcoli da risolvere per spegnere la sveglia.
struct ChallengeView: View {
    /// `nil` quando si provano i calcoli dalle impostazioni, senza sveglia.
    let wake: Wake?

    @Environment(\.dismiss) private var dismiss
    @State private var problem: MathProblem
    @State private var solvedCount = 0
    @State private var typed = ""
    @State private var errors = 0
    private let settings: AlarmSettings

    init(wake: Wake?) {
        self.wake = wake
        let settings = AlarmCenter.shared.settings
        self.settings = settings
        _problem = State(initialValue: .random(settings.operations, difficulty: settings.difficulty))
    }

    var body: some View {
        VStack(spacing: 20) {
            header
            Spacer(minLength: 0)
            VStack(spacing: 14) {
                Text(problem.text)
                    .font(.system(size: 56, weight: .bold, design: .rounded))
                    .minimumScaleFactor(0.5)
                    .lineLimit(1)
                    .accessibilityIdentifier("problem")
                Text(typed.isEmpty ? "?" : typed)
                    .font(.system(size: 44, weight: .semibold, design: .rounded))
                    .foregroundStyle(typed.isEmpty ? .tertiary : .primary)
                    .monospacedDigit()
                    .frame(maxWidth: .infinity, minHeight: 72)
                    .cardBackground()
                    .accessibilityLabel(typed.isEmpty ? "Nessuna risposta" : "Risposta \(typed)")
                Text(errors > 0 && typed.isEmpty ? "Risposta sbagliata: prova con questo." : " ")
                    .font(.subheadline)
                    .foregroundStyle(.red)
            }
            Spacer(minLength: 0)
            keypad
            if let wake, wake.snooze {
                Button("Posticipa di \(settings.snoozeMinutes) minuti") {
                    Task { await AlarmCenter.shared.snooze(key: wake.key) }
                }
                .frame(minHeight: 44)
            }
        }
        .padding(20)
        .background(Color(.systemGroupedBackground).ignoresSafeArea())
        .sensoryFeedback(.error, trigger: errors)
        .sensoryFeedback(.success, trigger: solvedCount)
        .onAppear {
            // Il suono non dipende da questa schermata: continua anche in background.
            if let wake, UIApplication.shared.applicationState != .background { Siren.shared.start(key: wake.key) }
        }
    }

    private var header: some View {
        VStack(spacing: 10) {
            HStack {
                Text(wake?.title ?? "Prova dei calcoli").font(.headline)
                Spacer()
                if wake == nil {
                    Button("Chiudi") { dismiss() }
                }
            }
            ProgressView(value: Double(solvedCount), total: Double(settings.challengeCount))
            Text("Risolti \(solvedCount) di \(settings.challengeCount)")
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private var keypad: some View {
        Grid(horizontalSpacing: 10, verticalSpacing: 10) {
            ForEach([[1, 2, 3], [4, 5, 6], [7, 8, 9]], id: \.self) { row in
                GridRow { ForEach(row, id: \.self) { digit($0) } }
            }
            GridRow {
                key("Cancella", systemImage: "delete.left") { typed = String(typed.dropLast()) }
                    .disabled(typed.isEmpty)
                digit(0)
                key("Conferma", systemImage: "checkmark", prominent: true, action: confirm)
                    .disabled(typed.isEmpty)
            }
        }
    }

    private func digit(_ n: Int) -> some View {
        Button { if typed.count < 6 { typed += "\(n)" } } label: {
            Text("\(n)")
                .font(.system(.title, design: .rounded, weight: .semibold))
                .frame(maxWidth: .infinity, minHeight: 60)
                .cardBackground(radius: Style.innerRadius)
        }
        .buttonStyle(.plain)
    }

    private func key(_ label: String, systemImage: String, prominent: Bool = false,
                     action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: systemImage)
                .font(.title2.weight(.semibold))
                .foregroundStyle(prominent ? AnyShapeStyle(.white) : AnyShapeStyle(.primary))
                .frame(maxWidth: .infinity, minHeight: 60)
                .background(prominent ? Color.accentColor : Color(.secondarySystemGroupedBackground),
                            in: RoundedRectangle(cornerRadius: Style.innerRadius, style: .continuous))
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
    }

    private func confirm() {
        if Int(typed) == problem.answer {
            solvedCount += 1
            errors = 0
        } else {
            errors += 1
        }
        typed = ""
        if solvedCount >= settings.challengeCount {
            if let wake { AlarmCenter.shared.solved(key: wake.key) } else { dismiss() }
            return
        }
        // Calcolo nuovo anche dopo un errore: non si può andare a tentativi.
        let previous = problem
        repeat {
            problem = .random(settings.operations, difficulty: settings.difficulty)
        } while problem == previous
    }
}

/// Finestra sopra a tutta l'app: copre anche i fogli già aperti.
@MainActor
enum ChallengeWindow {
    private static var window: UIWindow?

    static func update(for wake: Wake?) {
        window?.isHidden = true
        window = nil
        guard let wake,
              let scene = UIApplication.shared.connectedScenes.compactMap({ $0 as? UIWindowScene }).first else { return }
        let new = UIWindow(windowScene: scene)
        new.windowLevel = .alert
        new.rootViewController = UIHostingController(
            rootView: ChallengeView(wake: wake).environment(\.locale, .it).environment(\.calendar, .app))
        new.makeKeyAndVisible()
        window = new
    }
}

/// Chiede a iOS il tempo di finire un lavoro mentre l'app va in background.
@MainActor
enum BackgroundWork {
    static func run(_ work: @escaping @MainActor () async -> Void) {
        let token = Token()
        token.id = UIApplication.shared.beginBackgroundTask { token.end() }
        Task {
            await work()
            token.end()
        }
    }

    @MainActor
    private final class Token {
        var id = UIBackgroundTaskIdentifier.invalid

        func end() {
            guard id != .invalid else { return }
            UIApplication.shared.endBackgroundTask(id)
            id = .invalid
        }
    }
}
