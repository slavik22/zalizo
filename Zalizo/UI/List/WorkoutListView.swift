import SwiftUI

struct WorkoutListView: View {
    @Environment(WorkoutLibrary.self) private var library
    @State private var path: [UUID] = []
    @State private var running: Workout?

    var body: some View {
        NavigationStack(path: $path) {
            List {
                ForEach(library.workouts) { workout in
                    NavigationLink(value: workout.id) {
                        WorkoutRow(workout: workout)
                    }
                    .swipeActions(edge: .leading) {
                        Button {
                            running = workout
                        } label: {
                            Label("Старт", systemImage: "play.fill")
                        }
                        .tint(.green)
                    }
                    .swipeActions(edge: .trailing) {
                        Button(role: .destructive) {
                            library.delete(workout)
                        } label: {
                            Label("Видалити", systemImage: "trash")
                        }
                    }
                    .contextMenu {
                        Button("Почати", systemImage: "play.fill") { running = workout }
                        Button("Дублювати", systemImage: "plus.square.on.square") { library.duplicate(workout) }
                        ShareLink(item: workout.exportText())
                        Button("Видалити", systemImage: "trash", role: .destructive) { library.delete(workout) }
                    }
                }
            }
            .overlay {
                if library.workouts.isEmpty {
                    ContentUnavailableView(
                        "Немає тренувань",
                        systemImage: "timer",
                        description: Text("Натисніть «+», щоб створити тренування або взяти шаблон.")
                    )
                }
            }
            .navigationTitle("Таймери")
            .toolbar {
                ToolbarItem(placement: .primaryAction) {
                    Menu {
                        Button("Порожнє тренування", systemImage: "square.and.pencil") {
                            path.append(library.create().id)
                        }
                        Section("Шаблони") {
                            ForEach(WorkoutTemplate.allCases) { template in
                                Button {
                                    path.append(library.create(from: template).id)
                                } label: {
                                    Text(template.title)
                                    Text(template.subtitle)
                                }
                            }
                        }
                    } label: {
                        Image(systemName: "plus")
                    }
                }
            }
            .navigationDestination(for: UUID.self) { id in
                WorkoutEditorView(workoutID: id)
            }
            .fullScreenCover(item: $running) { workout in
                RunWorkoutView(workout: workout)
            }
            .alert("Помилка", isPresented: errorBinding) {
                Button("OK") { library.errorMessage = nil }
            } message: {
                Text(library.errorMessage ?? "")
            }
        }
    }

    private var errorBinding: Binding<Bool> {
        Binding(
            get: { library.errorMessage != nil },
            set: { if !$0 { library.errorMessage = nil } }
        )
    }
}

private struct WorkoutRow: View {
    let workout: Workout

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(workout.name)
                .font(.headline)
            HStack(spacing: 12) {
                Label(DurationFormatter.string(from: workout.totalDuration), systemImage: "clock")
                Label("\(workout.intervalCount) інтервалів", systemImage: "list.bullet")
            }
            .font(.subheadline)
            .foregroundStyle(.secondary)
            ScheduleStrip(schedule: workout.schedule(), height: 6)
        }
        .padding(.vertical, 4)
    }
}

#Preview {
    WorkoutListView()
        .environment(WorkoutLibrary(repository: InMemoryRepository(WorkoutTemplate.allCases.map { $0.make() })))
}
