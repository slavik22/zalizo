import SwiftUI

/// Що редагуємо в модальному вікні: новий вузол (куди вставити) або наявний.
private struct EditorSheet: Identifiable {
    enum Mode {
        case insert(parentID: UUID?)
        case update
    }

    let id = UUID()
    let node: WorkoutNode
    let mode: Mode
}

struct WorkoutEditorView: View {
    @Environment(WorkoutLibrary.self) private var library
    let workoutID: UUID

    @State private var sheet: EditorSheet?
    @State private var running: Workout?

    var body: some View {
        if let workout = library.workout(id: workoutID) {
            content(workout)
        } else {
            ContentUnavailableView("Тренування не знайдено", systemImage: "questionmark")
        }
    }

    private func content(_ workout: Workout) -> some View {
        List {
            Section {
                TextField("Назва", text: nameBinding(workout))
                    .font(.title3.weight(.semibold))
                VStack(alignment: .leading, spacing: 8) {
                    HStack {
                        Label(DurationFormatter.string(from: workout.totalDuration), systemImage: "clock")
                        Spacer()
                        Label("\(workout.intervalCount) інтервалів", systemImage: "list.bullet")
                    }
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    ScheduleStrip(schedule: workout.schedule())
                }
                .padding(.vertical, 4)
            }

            Section {
                let outline = workout.steps.outline()
                if outline.isEmpty {
                    Text("Додайте перший інтервал або блок повторів")
                        .foregroundStyle(.secondary)
                }
                ForEach(outline) { item in
                    OutlineRow(item: item)
                        .contentShape(Rectangle())
                        .onTapGesture { sheet = EditorSheet(node: item.node, mode: .update) }
                        .swipeActions {
                            Button("Видалити", systemImage: "trash", role: .destructive) {
                                library.mutate(workoutID) { $0.steps.remove(id: item.id) }
                            }
                        }
                        .contextMenu { contextMenu(for: item) }
                }
                addMenu(parentID: nil, title: "Додати")
            } header: {
                Text("Структура")
            } footer: {
                Text("Натисніть, щоб змінити. Утримуйте для перенесення або додавання всередину блоку.")
            }
        }
        .navigationTitle(workout.name)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ShareLink(item: workout.exportText())
        }
        .safeAreaInset(edge: .bottom) {
            Button {
                running = workout
            } label: {
                Label("Почати тренування", systemImage: "play.fill")
                    .font(.headline)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 6)
            }
            .buttonStyle(.borderedProminent)
            .tint(.green)
            .disabled(workout.totalDuration == 0)
            .padding()
            .background(.bar)
        }
        .sheet(item: $sheet) { sheet in
            editor(for: sheet)
        }
        .fullScreenCover(item: $running) { workout in
            RunWorkoutView(workout: workout)
        }
    }

    // MARK: - Pieces

    @ViewBuilder
    private func contextMenu(for item: OutlineItem) -> some View {
        if case .block(let block) = item.node {
            addMenu(parentID: block.id, title: "Додати в «\(block.title)»")
        }
        Button("Вгору", systemImage: "arrow.up") {
            library.mutate(workoutID) { $0.steps.move(id: item.id, by: -1) }
        }
        Button("Вниз", systemImage: "arrow.down") {
            library.mutate(workoutID) { $0.steps.move(id: item.id, by: 1) }
        }
        Button("Видалити", systemImage: "trash", role: .destructive) {
            library.mutate(workoutID) { $0.steps.remove(id: item.id) }
        }
    }

    private func addMenu(parentID: UUID?, title: String) -> some View {
        Menu {
            Button("Інтервал", systemImage: "timer") {
                sheet = EditorSheet(
                    node: .interval(Interval(name: "", kind: .work, duration: 30)),
                    mode: .insert(parentID: parentID)
                )
            }
            Button("Блок повторів", systemImage: "repeat") {
                sheet = EditorSheet(
                    node: .block(RepeatBlock(name: "", repetitions: 3, children: [])),
                    mode: .insert(parentID: parentID)
                )
            }
        } label: {
            Label(title, systemImage: "plus.circle.fill")
        }
    }

    @ViewBuilder
    private func editor(for sheet: EditorSheet) -> some View {
        switch sheet.node {
        case .interval(let interval):
            IntervalEditorView(interval: interval) { commit(.interval($0), mode: sheet.mode) }
        case .block(let block):
            BlockEditorView(block: block) { commit(.block($0), mode: sheet.mode) }
        }
    }

    private func commit(_ node: WorkoutNode, mode: EditorSheet.Mode) {
        library.mutate(workoutID) { workout in
            switch mode {
            case .insert(let parentID): workout.steps.append(node, toBlock: parentID)
            case .update: workout.steps.update(node)
            }
        }
    }

    private func nameBinding(_ workout: Workout) -> Binding<String> {
        Binding(
            get: { workout.name },
            set: { newName in library.mutate(workoutID) { $0.name = newName } }
        )
    }
}

private struct OutlineRow: View {
    let item: OutlineItem

    var body: some View {
        HStack(spacing: 10) {
            ForEach(0..<item.depth, id: \.self) { _ in
                Rectangle()
                    .fill(.quaternary)
                    .frame(width: 2)
                    .padding(.leading, 6)
            }
            switch item.node {
            case .interval(let interval):
                Image(systemName: interval.kind.symbol)
                    .foregroundStyle(interval.kind.color)
                    .frame(width: 24)
                VStack(alignment: .leading) {
                    Text(interval.title)
                    if !interval.name.isEmpty {
                        Text(interval.kind.title)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
                Spacer()
                Text(DurationFormatter.string(from: interval.duration))
                    .monospacedDigit()
                    .foregroundStyle(.secondary)

            case .block(let block):
                Image(systemName: "repeat")
                    .foregroundStyle(.tint)
                    .frame(width: 24)
                Text(block.title)
                    .fontWeight(.semibold)
                Text("×\(block.repetitions)")
                    .font(.subheadline.weight(.bold))
                    .padding(.horizontal, 8)
                    .padding(.vertical, 2)
                    .background(Capsule().fill(.tint.opacity(0.15)))
                Spacer()
                Text(DurationFormatter.string(from: block.totalDuration))
                    .monospacedDigit()
                    .foregroundStyle(.secondary)
            }
        }
        .frame(minHeight: 36)
    }
}
