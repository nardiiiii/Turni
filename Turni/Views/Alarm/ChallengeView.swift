import SwiftUI
import UIKit

/// Calcoli da risolvere per spegnere la sveglia.
struct ChallengeView: View {
    /// `nil` quando si provano i calcoli dalle impostazioni, senza sveglia.
    let wake: Wake?

    @Environment(\.dismiss) private var dismiss
    @State private var problem: MathProblem
    @State private var solvedCount = 0
    @State private var choices: [Int]
    /// Risposta appena toccata, finché non arriva il calcolo successivo.
    @State private var picked: Int?
    @State private var errors = 0
    private let settings: AlarmSettings

    init(wake: Wake?) {
        self.wake = wake
        let settings = AlarmCenter.shared.settings
        self.settings = settings
        let problem = MathProblem.random(settings.operations, difficulty: settings.difficulty)
        _problem = State(initialValue: problem)
        _choices = State(initialValue: problem.choices())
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
                Text(picked.map { $0 != problem.answer } ?? false ? "Risposta sbagliata" : "Tocca il risultato giusto")
                    .font(.subheadline)
                    .foregroundStyle(picked.map { $0 != problem.answer } ?? false ? AnyShapeStyle(.red) : AnyShapeStyle(.secondary))
                    .animation(nil, value: picked)
            }
            Spacer(minLength: 0)
            answers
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

    /// Tre pulsanti grandi, facili da toccare appena svegli.
    private var answers: some View {
        VStack(spacing: 12) {
            ForEach(choices, id: \.self) { choice in
                Button { answer(choice) } label: {
                    Text("\(choice)")
                        .font(.system(size: 34, weight: .semibold, design: .rounded))
                        .monospacedDigit()
                        .foregroundStyle(color(of: choice) == nil ? AnyShapeStyle(.primary) : AnyShapeStyle(.white))
                        .frame(maxWidth: .infinity, minHeight: 80)
                        .background(color(of: choice) ?? Color(.secondarySystemGroupedBackground),
                                    in: RoundedRectangle(cornerRadius: Style.innerRadius, style: .continuous))
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("choice")
            }
        }
        .allowsHitTesting(picked == nil)
    }

    /// Dopo il tocco: verde la risposta giusta, rossa quella sbagliata.
    private func color(of choice: Int) -> Color? {
        guard let picked else { return nil }
        if choice == problem.answer { return .green }
        return choice == picked ? .red : nil
    }

    private func answer(_ choice: Int) {
        guard picked == nil else { return }
        let isCorrect = choice == problem.answer
        withAnimation(.snappy) {
            picked = choice
            if isCorrect { solvedCount += 1 } else { errors += 1 }
        }
        if solvedCount >= settings.challengeCount {
            if let wake { AlarmCenter.shared.solved(key: wake.key) } else { dismiss() }
            return
        }
        Task {
            // Dopo un errore la pausa è più lunga: non conviene toccare a caso.
            try? await Task.sleep(for: .seconds(isCorrect ? 0.4 : 1.5))
            withAnimation(.snappy) { nextProblem() }
        }
    }

    /// Calcolo nuovo anche dopo un errore: non si può andare a tentativi.
    private func nextProblem() {
        let previous = problem
        repeat {
            problem = .random(settings.operations, difficulty: settings.difficulty)
        } while problem == previous
        choices = problem.choices()
        picked = nil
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
