import Foundation

enum WeightFormatter {
    /// 60.0 → "60", 62.5 → "62.5"
    static func string(_ value: Double) -> String {
        let rounded = (value * 100).rounded() / 100
        if rounded == rounded.rounded(), abs(rounded) < 1_000_000 {
            return String(Int(rounded))
        }
        return String(format: "%g", rounded)
    }

    /// Приймає і крапку, і кому як десятковий роздільник.
    static func parse(_ text: String) -> Double? {
        let normalized = text.replacingOccurrences(of: ",", with: ".").trimmingCharacters(in: .whitespaces)
        return normalized.isEmpty ? nil : Double(normalized)
    }

    static func volume(_ value: Double) -> String {
        "\(Int(value.rounded()).formatted()) кг"
    }
}

enum Plural {
    /// Українські форми множини: 1 підхід, 2 підходи, 5 підходів.
    static func uk(_ count: Int, _ one: String, _ few: String, _ many: String) -> String {
        let mod10 = count % 10
        let mod100 = count % 100
        let word: String
        if mod10 == 1 && mod100 != 11 {
            word = one
        } else if (2...4).contains(mod10) && !(12...14).contains(mod100) {
            word = few
        } else {
            word = many
        }
        return "\(count) \(word)"
    }
}

extension Array {
    subscript(safe index: Int) -> Element? {
        indices.contains(index) ? self[index] : nil
    }
}
