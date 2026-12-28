import Foundation

/// Preferenze della sezione Sveglia.
struct AlarmSettings: Codable, Equatable {
    var isEnabled = false
    var snoozeEnabled = true
    var snoozeMinutes = 9
    var challengeEnabled = false
    var challengeCount = 3
    var difficulty = MathDifficulty.medium
    var operations: Set<MathOperation> = [.addition, .multiplication]

    static let snoozeChoices = [5, 9, 10, 15]

    private static let key = "alarmSettings"

    static func load() -> AlarmSettings {
        guard let data = UserDefaults.standard.data(forKey: key),
              let value = try? JSONDecoder().decode(AlarmSettings.self, from: data) else { return .init() }
        return value
    }

    func save() {
        guard let data = try? JSONEncoder().encode(self) else { return }
        UserDefaults.standard.set(data, forKey: Self.key)
    }
}
