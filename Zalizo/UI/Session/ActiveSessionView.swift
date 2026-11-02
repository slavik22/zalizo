import SwiftUI

private struct IntervalRun: Identifiable {
    let itemID: UUID
    let workout: Workout
    var id: UUID { itemID }
}

/// Екран активного тренування: таблиця підходів, таймер відпочинку, скасування дій.
struct ActiveSessionView: View {
    @Environment(TrainingRecorder.self) private var recorder
    @Environment(WorkoutLibrary.self) private var workouts
    @Environment(ExerciseLibrary.self) private var library

    @State private var showExercisePicker = false
    @State private var showIntervalPicker = false
    @State private var confirmFinish = false
    @State private var confirmDiscard = false
    @State private var runningIntervals: IntervalRun?

    var body: some View {
        NavigationStack {
            if let session = recorder.session {
                content(session)
            }
        }
    }

    private func content(_ session: TrainingSession) -> some View {
        let analyzer = recorder.analyzer
        return List {
            Section {
                SessionStatsHeader(session: session)
            }

            ForEach(session.items) { item in
                switch item {
                case .exercise(let exercise):
                    exerciseSection(exercise, previous: analyzer.lastSets(for: exercise.exerciseID, before: session.startedAt))
                case .intervals(let intervals):
                    intervalsSection(intervals)
                }
            }

            Section {
                Button("Додати вправу", systemImage: "plus") { showExercisePicker = true }
                Button("Додати інтервальне тренування", systemImage: "timer") { showIntervalPicker = true }
            }

            Section {
                Button("Скасувати тренування", role: .destructive) { confirmDiscard = true }
            }
        }
        .listSectionSpacing(.compact)
        .scrollDismissesKeyboard(.interactively)
        .navigationTitle(session.name)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarLeading) {
                Button {
                    recorder.isPresented = false
                } label: {
                    Image(systemName: "chevron.down")
                }
                .accessibilityLabel("Згорнути")
            }
            ToolbarItem(placement: .topBarTrailing) {
                Button {
                    recorder.undo()
                } label: {
                    Image(systemName: "arrow.uturn.backward")
                }
                .disabled(!recorder.canUndo)
                .accessibilityLabel("Скасувати дію")
            }
            ToolbarItem(placement: .topBarTrailing) {
                Button("Завершити") { confirmFinish = true }
                    .buttonStyle(.borderedProminent)
                    .tint(.green)
            }
            ToolbarItemGroup(placement: .keyboard) {
                Spacer()
                Button("Готово") { hideKeyboard() }
            }
        }
        .safeAreaInset(edge: .bottom) {
            if recorder.restTimer.isActive {
                RestTimerBar(timer: recorder.restTimer)
            }
        }
        .sheet(isPresented: $showExercisePicker) {
            ExercisePickerView { recorder.addExercises($0) }
        }
        .sheet(isPresented: $showIntervalPicker) {
            IntervalWorkoutPicker { recorder.addIntervals($0) }
        }
        .fullScreenCover(item: $runningIntervals) { run in
            RunWorkoutView(workout: run.workout) {
                recorder.markIntervalsCompleted(run.itemID)
            }
        }
        .confirmationDialog(
            session.hasCompletedWork ? "Завершити тренування?" : "Немає виконаних підходів",
            isPresented: $confirmFinish,
            titleVisibility: .visible
        ) {
            if session.hasCompletedWork {
                Button("Завершити й зберегти") { recorder.finish() }
            } else {
                Button("Скасувати тренування", role: .destructive) { recorder.discard() }
            }
        } message: {
            Text(session.hasCompletedWork
                 ? "Збережуться лише позначені ✓ підходи."
                 : "Позначте хоча б один підхід ✓, щоб зберегти тренування.")
        }
        .confirmationDialog("Скасувати тренування?", isPresented: $confirmDiscard, titleVisibility: .visible) {
            Button("Скасувати без збереження", role: .destructive) { recorder.discard() }
        }
    }

    // MARK: - Вправа

    @ViewBuilder
    private func exerciseSection(_ exercise: LoggedExercise, previous: [SetValues]?) -> some View {
        let strategy = exercise.tracking.strategy
        Section {
            HStack(spacing: 8) {
                Text("Підхід").frame(width: 44, alignment: .leading)
                Text("Попереднє").frame(maxWidth: .infinity, alignment: .leading)
                ForEach(strategy.fields) { field in
                    Text(field.title).frame(width: 64)
                }
                Image(systemName: "checkmark").frame(width: 36)
            }
            .font(.caption.weight(.semibold))
            .foregroundStyle(.secondary)

            ForEach(Array(exercise.sets.enumerated()), id: \.element.id) { index, set in
                SetRow(
                    index: index,
                    set: set,
                    previous: previous?[safe: index],
                    strategy: strategy,
                    values: Binding(
                        get: { set.values },
                        set: { recorder.updateValues($0, set: set.id, in: exercise.id) }
                    )
                ) {
                    hideKeyboard()
                    if !recorder.toggleSet(set.id, in: exercise.id) {
                        UINotificationFeedbackGenerator().notificationOccurred(.error)
                    }
                }
                .listRowBackground(set.isCompleted ? Color.green.opacity(0.15) : nil)
                .swipeActions {
                    Button("Видалити", systemImage: "trash", role: .destructive) {
                        recorder.removeSet(set.id, from: exercise.id)
                    }
                }
            }

            Button("Додати підхід", systemImage: "plus") {
                recorder.addSet(to: exercise.id)
            }
            .font(.subheadline.weight(.medium))
        } header: {
            HStack(spacing: 10) {
                ExerciseBadge(exercise: library.exercise(id: exercise.exerciseID), size: 40)
                Text(exercise.exerciseName)
                    .font(.headline)
                    .foregroundStyle(.tint)
                    .textCase(nil)
                Spacer()
                Menu {
                    Picker(selection: Binding(
                        get: { exercise.restSeconds },
                        set: { recorder.setRest($0, for: exercise.id) }
                    )) {
                        ForEach(RestOptions.all, id: \.self) { Text(RestOptions.title($0)).tag($0) }
                    } label: {
                        Label("Відпочинок: \(RestOptions.title(exercise.restSeconds))", systemImage: "timer")
                    }
                    .pickerStyle(.menu)
                    Button("Видалити вправу", systemImage: "trash", role: .destructive) {
                        recorder.removeItem(exercise.id)
                    }
                } label: {
                    Image(systemName: "ellipsis.circle")
                        .font(.title3)
                }
            }
        }
    }

    // MARK: - Інтервали

    private func intervalsSection(_ intervals: LoggedIntervals) -> some View {
        Section {
            HStack(spacing: 12) {
                Image(systemName: "timer")
                    .font(.title3)
                    .foregroundStyle(.orange)
                    .frame(width: 40, height: 40)
                    .background(Circle().fill(.orange.opacity(0.15)))
                VStack(alignment: .leading) {
                    Text(intervals.workoutName).font(.headline)
                    Text(DurationFormatter.string(from: intervals.duration))
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
                Spacer()
                if intervals.isCompleted {
                    Label("Виконано", systemImage: "checkmark.circle.fill")
                        .foregroundStyle(.green)
                        .font(.subheadline.weight(.semibold))
                } else {
                    Button("Запустити") {
                        if let workout = workouts.workout(id: intervals.workoutID) {
                            runningIntervals = IntervalRun(itemID: intervals.id, workout: workout)
                        }
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(.orange)
                }
            }
            .swipeActions {
                Button("Видалити", systemImage: "trash", role: .destructive) {
                    recorder.removeItem(intervals.id)
                }
            }
        } header: {
            Text("Інтервали")
        }
    }
}

// MARK: - Рядок підходу

private struct SetRow: View {
    let index: Int
    let set: LoggedSet
    let previous: SetValues?
    let strategy: any TrackingStrategy
    @Binding var values: SetValues
    let onToggle: () -> Void

    var body: some View {
        HStack(spacing: 8) {
            Text("\(index + 1)")
                .font(.headline)
                .frame(width: 44, alignment: .leading)
            Text(previous.map(strategy.format) ?? "—")
                .font(.caption)
                .foregroundStyle(.secondary)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
                .frame(maxWidth: .infinity, alignment: .leading)
            ForEach(strategy.fields) { field in
                NumberField(
                    placeholder: set.target[field].map(WeightFormatter.string) ?? "—",
                    value: $values[field],
                    allowsDecimal: field.allowsDecimal
                )
                .setFieldStyle()
            }
            Button(action: onToggle) {
                Image(systemName: "checkmark")
                    .font(.subheadline.bold())
                    .foregroundStyle(set.isCompleted ? .white : .secondary)
                    .frame(width: 36, height: 32)
                    .background(RoundedRectangle(cornerRadius: 8).fill(set.isCompleted ? Color.green : Color(.tertiarySystemFill)))
            }
            .buttonStyle(.plain)
            .accessibilityLabel(set.isCompleted ? "Зняти позначку" : "Виконано")
        }
    }
}

private struct SessionStatsHeader: View {
    let session: TrainingSession

    var body: some View {
        TimelineView(.periodic(from: .now, by: 1)) { context in
            HStack {
                stat("Тривалість", DurationFormatter.string(from: context.date.timeIntervalSince(session.startedAt)))
                Divider()
                stat("Об'єм", WeightFormatter.volume(session.totalVolume))
                Divider()
                stat("Підходи", "\(session.completedSetCount)")
            }
        }
    }

    private func stat(_ title: String, _ value: String) -> some View {
        VStack(spacing: 2) {
            Text(title).font(.caption).foregroundStyle(.secondary)
            Text(value).font(.headline).monospacedDigit()
        }
        .frame(maxWidth: .infinity)
    }
}

struct RestTimerBar: View {
    let timer: RestTimer

    var body: some View {
        VStack(spacing: 10) {
            ProgressView(value: timer.progress)
                .tint(.teal)
            HStack {
                Button("−15") { timer.adjust(by: -15) }
                Spacer()
                VStack(spacing: 0) {
                    Text("Відпочинок").font(.caption).foregroundStyle(.secondary)
                    Text(DurationFormatter.countdown(from: timer.remaining))
                        .font(.title.bold())
                        .monospacedDigit()
                        .contentTransition(.numericText(countsDown: true))
                }
                Spacer()
                Button("+15") { timer.adjust(by: 15) }
                Button("Пропустити") { timer.stop() }
                    .tint(.teal)
            }
            .buttonStyle(.bordered)
        }
        .padding()
        .background(.regularMaterial)
    }
}
