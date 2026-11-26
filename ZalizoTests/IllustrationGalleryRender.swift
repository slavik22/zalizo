import SwiftUI
import Testing
@testable import Zalizo

/// Рендерить усі патерни в одну картинку для візуальної перевірки.
/// Запускається лише коли задано змінну середовища SNAPSHOT_DIR.
@Suite("Галерея ілюстрацій")
struct IllustrationGalleryRender {

    @Test(.enabled(if: ProcessInfo.processInfo.environment["SNAPSHOT_DIR"] != nil))
    func renderGallery() throws {
        let dir = ProcessInfo.processInfo.environment["SNAPSHOT_DIR"]!
        for (suffix, progress) in [("start", 0.0), ("end", 1.0)] {
            let view = Gallery(progress: progress)
            let renderer = ImageRenderer(content: view)
            renderer.scale = 2
            let image = try #require(renderer.uiImage)
            let data = try #require(image.pngData())
            try data.write(to: URL(fileURLWithPath: dir).appendingPathComponent("gallery-\(suffix).png"))
        }
    }
}

private struct Gallery: View {
    let progress: Double

    var body: some View {
        let patterns = MovementPattern.allCases
        let columns = 6
        VStack(alignment: .leading, spacing: 8) {
            ForEach(0..<Int((Double(patterns.count) / Double(columns)).rounded(.up)), id: \.self) { row in
                HStack(spacing: 8) {
                    ForEach(0..<columns, id: \.self) { column in
                        let index = row * columns + column
                        if index < patterns.count {
                            let pattern = patterns[index]
                            VStack(spacing: 2) {
                                ExerciseFigure(
                                    illustration: ExerciseIllustration(
                                        pattern: pattern,
                                        implement: implement(for: pattern),
                                        highlight: [.thigh],
                                        muscle: .chest
                                    ),
                                    staticProgress: progress
                                )
                                .frame(width: 150, height: 150)
                                .background(Color.red.opacity(0.08))
                                Text(pattern.rawValue).font(.caption2)
                            }
                        }
                    }
                }
            }
        }
        .padding(8)
        .background(Color.white)
        .environment(\.colorScheme, .light)
    }

    private func implement(for pattern: MovementPattern) -> Implement {
        switch pattern {
        case .benchPress, .inclinePress, .deadlift, .romanianDeadlift, .row, .overheadPress, .curl, .skullCrusher, .squat, .hipThrust, .preacherCurl: .barbell
        case .fly, .lateralRaise, .overheadExtension, .wristCurl, .splitSquat: .dumbbell
        case .kettlebellSwing: .kettlebell
        default: .none
        }
    }
}
