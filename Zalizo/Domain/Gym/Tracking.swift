import Foundation

/// Значення одного підходу. Поля опціональні: залежно від типу вправи
/// використовуються лише деякі з них.
struct SetValues: Codable, Hashable, Sendable {
    var weight: Double?
    var reps: Int?
    var duration: TimeInterval?

    init(weight: Double? = nil, reps: Int? = nil, duration: TimeInterval? = nil) {
        self.weight = weight
        self.reps = reps
        self.duration = duration
    }

    var isEmpty: Bool { weight == nil && reps == nil && duration == nil }

    /// Порожні поля беруться з підказки (план або попереднє тренування).
    func filled(from fallback: SetValues) -> SetValues {
        SetValues(
            weight: weight ?? fallback.weight,
            reps: reps ?? fallback.reps,
            duration: duration ?? fallback.duration
        )
    }

    /// Уніфікований доступ до поля — щоб UI міг будувати поля вводу за списком `fields` стратегії.
    subscript(field: SetField) -> Double? {
        get {
            switch field {
            case .weight: weight
            case .reps: reps.map(Double.init)
            case .duration: duration
            }
        }
        set {
            switch field {
            case .weight: weight = newValue
            case .reps: reps = newValue.map { Int($0) }
            case .duration: duration = newValue
            }
        }
    }
}

enum SetField: String, Hashable, Identifiable, Sendable {
    case weight, reps, duration

    var id: String { rawValue }

    var title: String {
        switch self {
        case .weight: "кг"
        case .reps: "Повт"
        case .duration: "Сек"
        }
    }

    var allowsDecimal: Bool { self == .weight }
}

// MARK: - Strategy: оцінка одноповторного максимуму

/// **Strategy.** Різні формули оцінки 1ПМ (максимальної ваги на один повтор)
/// взаємозамінні — стратегія відстеження не знає, яка саме формула використовується.
protocol OneRepMaxFormula {
    var name: String { get }
    func estimate(weight: Double, reps: Int) -> Double
}

struct EpleyFormula: OneRepMaxFormula {
    var name: String { "Epley" }

    func estimate(weight: Double, reps: Int) -> Double {
        guard weight > 0, reps > 0 else { return 0 }
        return reps == 1 ? weight : weight * (1 + Double(reps) / 30)
    }
}

struct BrzyckiFormula: OneRepMaxFormula {
    var name: String { "Brzycki" }

    func estimate(weight: Double, reps: Int) -> Double {
        guard weight > 0, reps > 0 else { return 0 }
        return weight * 36 / Double(37 - min(reps, 36))
    }
}

// MARK: - Strategy: як відстежувати вправу

/// **Strategy.** Інкапсулює все, що відрізняється між типами вправ:
/// які поля вводити, що вважати завершеним підходом, як рахувати об'єм і рекорди.
/// Додати новий тип (наприклад, «дистанція») = нова стратегія, без змін у UI чи аналітиці.
protocol TrackingStrategy {
    var fields: [SetField] { get }
    /// Назва метрики, за якою визначаємо прогрес і рекорди.
    var scoreTitle: String { get }
    func isComplete(_ values: SetValues) -> Bool
    func volume(of values: SetValues) -> Double
    func score(of values: SetValues) -> Double
    func format(_ values: SetValues) -> String
    func formatScore(_ score: Double) -> String
}

extension TrackingStrategy {
    func volume(of values: SetValues) -> Double { 0 }
}

struct WeightRepsTracking: TrackingStrategy {
    var formula: any OneRepMaxFormula = EpleyFormula()

    var fields: [SetField] { [.weight, .reps] }
    var scoreTitle: String { "1ПМ (оцінка)" }

    func isComplete(_ values: SetValues) -> Bool {
        (values.reps ?? 0) > 0 && (values.weight ?? -1) >= 0
    }

    func volume(of values: SetValues) -> Double {
        (values.weight ?? 0) * Double(values.reps ?? 0)
    }

    func score(of values: SetValues) -> Double {
        formula.estimate(weight: values.weight ?? 0, reps: values.reps ?? 0)
    }

    func format(_ values: SetValues) -> String {
        "\(WeightFormatter.string(values.weight ?? 0)) кг × \(values.reps ?? 0)"
    }

    func formatScore(_ score: Double) -> String {
        "\(WeightFormatter.string((score * 10).rounded() / 10)) кг"
    }
}

struct RepsTracking: TrackingStrategy {
    var fields: [SetField] { [.reps] }
    var scoreTitle: String { "Повтори" }

    func isComplete(_ values: SetValues) -> Bool { (values.reps ?? 0) > 0 }
    func score(of values: SetValues) -> Double { Double(values.reps ?? 0) }
    func format(_ values: SetValues) -> String { "\(values.reps ?? 0) повт" }
    func formatScore(_ score: Double) -> String { "\(Int(score)) повт" }
}

struct DurationTracking: TrackingStrategy {
    var fields: [SetField] { [.duration] }
    var scoreTitle: String { "Час" }

    func isComplete(_ values: SetValues) -> Bool { (values.duration ?? 0) > 0 }
    func score(of values: SetValues) -> Double { values.duration ?? 0 }
    func format(_ values: SetValues) -> String { DurationFormatter.string(from: values.duration ?? 0) }
    func formatScore(_ score: Double) -> String { DurationFormatter.string(from: score) }
}

extension TrackingType {
    /// Фабричний метод: обирає стратегію для типу вправи.
    var strategy: any TrackingStrategy {
        switch self {
        case .weightReps: WeightRepsTracking()
        case .reps: RepsTracking()
        case .duration: DurationTracking()
        }
    }
}
