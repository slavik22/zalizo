import SwiftData
import SwiftUI

/// Composition Root: тут створюються залежності, далі вони передаються вниз через environment.
@main
struct ZalizoApp: App {
    @State private var workouts: WorkoutLibrary
    private let container: ModelContainer

    init() {
        do {
            container = try ModelContainer(for: StoredDocument.self, configurations: ModelConfiguration("Zalizo"))
        } catch {
            fatalError("Не вдалося відкрити сховище: \(error)")
        }
        let workouts = WorkoutLibrary(repository: SwiftDataRepository<Workout>(context: container.mainContext))
        if workouts.items.isEmpty {
            for template in [WorkoutTemplate.demo, .tabata, .hiit] {
                workouts.create(from: template)
            }
        }
        _workouts = State(initialValue: workouts)
    }

    var body: some Scene {
        WindowGroup {
            WorkoutListView()
                .environment(\.locale, Locale(identifier: "uk_UA"))
                .environment(workouts)
        }
    }
}
