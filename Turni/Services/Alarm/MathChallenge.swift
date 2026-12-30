import Foundation

enum MathDifficulty: String, Codable, CaseIterable, Identifiable {
    case easy, medium, hard
    var id: Self { self }

    var title: String {
        switch self {
        case .easy: "Facile"
        case .medium: "Media"
        case .hard: "Difficile"
        }
    }
}

enum MathOperation: String, Codable, CaseIterable, Identifiable {
    case addition, subtraction, multiplication, division
    var id: Self { self }

    var title: String {
        switch self {
        case .addition: "Addizioni"
        case .subtraction: "Sottrazioni"
        case .multiplication: "Moltiplicazioni"
        case .division: "Divisioni"
        }
    }

    var symbol: String {
        switch self {
        case .addition: "+"
        case .subtraction: "−"
        case .multiplication: "×"
        case .division: "÷"
        }
    }

    var systemImage: String {
        switch self {
        case .addition: "plus"
        case .subtraction: "minus"
        case .multiplication: "multiply"
        case .division: "divide"
        }
    }
}

/// Un calcolo da risolvere. Il risultato è sempre un numero intero positivo o zero.
struct MathProblem: Equatable {
    let left: Int
    let right: Int
    let operation: MathOperation

    var text: String { "\(left) \(operation.symbol) \(right)" }

    var answer: Int {
        switch operation {
        case .addition: left + right
        case .subtraction: left - right
        case .multiplication: left * right
        case .division: left / right
        }
    }

    /// Tre risposte in ordine casuale: una giusta e due sbagliate ma verosimili.
    func choices() -> [Int] {
        let offsets = switch operation {
        case .addition, .subtraction: [1, 2, 10]
        case .multiplication: [left, right, 10]
        case .division: [1, 2, 3]
        }
        let wrong = Set(offsets.flatMap { [answer - $0, answer + $0] }).filter { $0 >= 0 && $0 != answer }
        return (wrong.shuffled().prefix(2) + [answer]).shuffled()
    }

    static func random(_ operations: Set<MathOperation>, difficulty: MathDifficulty) -> MathProblem {
        let operation = operations.randomElement() ?? .addition
        switch operation {
        case .addition, .subtraction:
            let range = switch difficulty {
            case .easy: 2...20
            case .medium: 15...99
            case .hard: 100...999
            }
            let a = Int.random(in: range), b = Int.random(in: range)
            return operation == .addition
                ? MathProblem(left: a, right: b, operation: operation)
                : MathProblem(left: max(a, b), right: min(a, b), operation: operation)
        case .multiplication:
            let (x, y) = switch difficulty {
            case .easy: (2...9, 2...9)
            case .medium: (11...19, 3...9)
            case .hard: (12...29, 12...29)
            }
            return MathProblem(left: .random(in: x), right: .random(in: y), operation: operation)
        case .division:
            // Si parte dal risultato, così la divisione è sempre esatta.
            let (quotient, divisor) = switch difficulty {
            case .easy: (2...9, 2...9)
            case .medium: (11...25, 3...9)
            case .hard: (12...49, 6...19)
            }
            let d = Int.random(in: divisor)
            return MathProblem(left: d * .random(in: quotient), right: d, operation: operation)
        }
    }
}
