import Foundation

/// Абстракція над годинником (**Dependency Inversion**). Сесія залежить від протоколу,
/// а не від `Date()` напряму, тому в тестах час можна «перемотувати» вручну.
protocol TimeSource {
    var now: Date { get }
}

struct SystemTimeSource: TimeSource {
    var now: Date { Date() }
}
