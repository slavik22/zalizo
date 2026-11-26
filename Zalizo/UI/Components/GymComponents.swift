import SwiftUI

/// Поле для числа, яке не «з'їдає» введення: локальний текст синхронізується з моделлю
/// лише тоді, коли значення справді відрізняється (наприклад, після «Скасувати»).
struct NumberField: View {
    let placeholder: String
    @Binding var value: Double?
    var allowsDecimal = true

    @State private var text = ""

    var body: some View {
        TextField(placeholder, text: $text)
            .keyboardType(allowsDecimal ? .decimalPad : .numberPad)
            .multilineTextAlignment(.center)
            .monospacedDigit()
            .onAppear { text = Self.format(value) }
            .onChange(of: text) { _, newText in
                let parsed = WeightFormatter.parse(newText)
                if parsed != value { value = parsed }
            }
            .onChange(of: value) { _, newValue in
                if WeightFormatter.parse(text) != newValue { text = Self.format(newValue) }
            }
    }

    static func format(_ value: Double?) -> String {
        value.map(WeightFormatter.string) ?? ""
    }
}

extension View {
    func setFieldStyle(width: CGFloat = 64) -> some View {
        frame(width: width)
            .padding(.vertical, 6)
            .background(RoundedRectangle(cornerRadius: 8).fill(Color(.tertiarySystemFill)))
    }
}

func hideKeyboard() {
    UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
}

enum RestOptions {
    static let all = [0, 30, 45, 60, 75, 90, 120, 150, 180, 240, 300]

    static func title(_ seconds: Int) -> String {
        seconds == 0 ? "Без відпочинку" : DurationFormatter.string(from: TimeInterval(seconds))
    }
}

extension MuscleGroup {
    var color: Color {
        switch self {
        case .chest: .red
        case .back: .blue
        case .shoulders: .orange
        case .biceps, .triceps, .forearms: .purple
        case .quads, .hamstrings, .glutes, .calves: .green
        case .core: .yellow
        case .cardio, .fullBody: .pink
        }
    }
}

/// Мініатюра вправи: ілюстрація в єдиному стилі на тлі кольору групи м'язів.
struct ExerciseBadge: View {
    let exercise: Exercise?
    var size: CGFloat = 40
    var animated = false

    var body: some View {
        let color = exercise?.muscle.color ?? .gray
        ZStack {
            RoundedRectangle(cornerRadius: size * 0.24, style: .continuous)
                .fill(color.opacity(0.13))
            if let exercise {
                ExerciseFigure(illustration: .make(for: exercise), animated: animated)
                    .padding(size * 0.06)
            } else {
                Image(systemName: "questionmark")
                    .foregroundStyle(color)
            }
        }
        .frame(width: size, height: size)
    }
}

extension PlannedExercise {
    func setsSummary(_ tracking: TrackingType) -> String {
        guard let first = sets.first else { return "Без підходів" }
        let uniform = sets.allSatisfy { $0 == first }
        guard uniform else { return Plural.uk(sets.count, "підхід", "підходи", "підходів") }
        switch tracking {
        case .weightReps:
            let weight = first.weight.map { " · \(WeightFormatter.string($0)) кг" } ?? ""
            return "\(sets.count) × \(first.reps ?? 0)\(weight)"
        case .reps:
            return "\(sets.count) × \(first.reps ?? 0) повт"
        case .duration:
            return "\(sets.count) × \(DurationFormatter.string(from: first.duration ?? 0))"
        }
    }
}

// MARK: - Вибір вправ

struct ExercisePickerView: View {
    @Environment(ExerciseLibrary.self) private var library
    @Environment(\.dismiss) private var dismiss
    let onAdd: ([Exercise]) -> Void

    @State private var query = ""
    @State private var muscle: MuscleGroup?
    @State private var selected: [String] = []
    @State private var showCustomForm = false

    var body: some View {
        NavigationStack {
            List {
                Section {
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack {
                            chip(title: "Усі", isOn: muscle == nil) { muscle = nil }
                            ForEach(MuscleGroup.allCases) { group in
                                chip(title: group.title, isOn: muscle == group) { muscle = group }
                            }
                        }
                        .padding(.horizontal)
                    }
                    .listRowInsets(EdgeInsets(top: 8, leading: 0, bottom: 8, trailing: 0))
                }

                Section {
                    ForEach(library.search(query, muscle: muscle)) { exercise in
                        Button {
                            toggle(exercise.id)
                        } label: {
                            HStack(spacing: 12) {
                                ExerciseBadge(exercise: exercise, size: 36)
                                VStack(alignment: .leading) {
                                    Text(exercise.name).foregroundStyle(.primary)
                                    Text("\(exercise.muscle.title) · \(exercise.equipment.title)")
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                }
                                Spacer()
                                if let index = selected.firstIndex(of: exercise.id) {
                                    Text("\(index + 1)")
                                        .font(.caption.bold())
                                        .foregroundStyle(.white)
                                        .frame(width: 24, height: 24)
                                        .background(Circle().fill(.tint))
                                }
                            }
                        }
                    }
                }
            }
            .searchable(text: $query, prompt: "Пошук вправи")
            .navigationTitle("Вправи")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Скасувати") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(selected.isEmpty ? "Додати" : "Додати (\(selected.count))") {
                        onAdd(selected.compactMap(library.exercise(id:)))
                        dismiss()
                    }
                    .disabled(selected.isEmpty)
                }
                ToolbarItem(placement: .bottomBar) {
                    Button("Створити свою вправу", systemImage: "plus") { showCustomForm = true }
                }
            }
            .sheet(isPresented: $showCustomForm) {
                CustomExerciseForm { selected.append($0.id) }
            }
        }
    }

    private func toggle(_ id: String) {
        if let index = selected.firstIndex(of: id) {
            selected.remove(at: index)
        } else {
            selected.append(id)
        }
    }

    private func chip(title: String, isOn: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.subheadline.weight(.medium))
                .padding(.horizontal, 12)
                .padding(.vertical, 6)
                .background(Capsule().fill(isOn ? AnyShapeStyle(.tint) : AnyShapeStyle(Color(.tertiarySystemFill))))
                .foregroundStyle(isOn ? .white : .primary)
        }
        .buttonStyle(.plain)
    }
}

struct CustomExerciseForm: View {
    @Environment(ExerciseLibrary.self) private var library
    @Environment(\.dismiss) private var dismiss
    var onCreate: (Exercise) -> Void = { _ in }

    @State private var name = ""
    @State private var muscle = MuscleGroup.chest
    @State private var equipment = Equipment.machine
    @State private var tracking = TrackingType.weightReps

    var body: some View {
        NavigationStack {
            Form {
                TextField("Назва, напр. Pec Deck", text: $name)
                Picker("Група м'язів", selection: $muscle) {
                    ForEach(MuscleGroup.allCases) { Text($0.title).tag($0) }
                }
                Picker("Обладнання", selection: $equipment) {
                    ForEach(Equipment.allCases) { Text($0.title).tag($0) }
                }
                Picker("Що записувати", selection: $tracking) {
                    ForEach(TrackingType.allCases) { Text($0.title).tag($0) }
                }
            }
            .navigationTitle("Нова вправа")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Скасувати") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Зберегти") {
                        let exercise = Exercise.custom(
                            name: name.trimmingCharacters(in: .whitespaces),
                            muscle: muscle, equipment: equipment, tracking: tracking
                        )
                        library.addCustom(exercise)
                        onCreate(exercise)
                        dismiss()
                    }
                    .disabled(name.trimmingCharacters(in: .whitespaces).isEmpty)
                }
            }
        }
    }
}

// MARK: - Вибір інтервального тренування

struct IntervalWorkoutPicker: View {
    @Environment(WorkoutLibrary.self) private var workouts
    @Environment(\.dismiss) private var dismiss
    let onPick: (Workout) -> Void

    var body: some View {
        NavigationStack {
            List(workouts.workouts) { workout in
                Button {
                    onPick(workout)
                    dismiss()
                } label: {
                    VStack(alignment: .leading, spacing: 6) {
                        HStack {
                            Text(workout.name).font(.headline).foregroundStyle(.primary)
                            Spacer()
                            Text(DurationFormatter.string(from: workout.totalDuration))
                                .foregroundStyle(.secondary)
                        }
                        ScheduleStrip(schedule: workout.schedule(), height: 6)
                    }
                    .padding(.vertical, 4)
                }
            }
            .overlay {
                if workouts.workouts.isEmpty {
                    ContentUnavailableView("Немає таймерів", systemImage: "timer", description: Text("Створіть їх на вкладці «Таймери»."))
                }
            }
            .navigationTitle("Інтервальне тренування")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Скасувати") { dismiss() }
                }
            }
        }
    }
}
