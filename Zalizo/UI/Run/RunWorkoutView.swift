import SwiftUI

struct RunWorkoutView: View {
    @Environment(\.dismiss) private var dismiss
    @State private var session: WorkoutSession
    // Спостерігачі живуть стільки, скільки екран; сесія тримає їх слабко.
    @State private var sound = SoundCuePlayer()
    @State private var haptics = HapticFeedback()
    @State private var confirmExit = false
    /// Викликається після завершення — так програма залу дізнається, що інтервали виконано.
    private let onFinish: (() -> Void)?

    init(workout: Workout, onFinish: (() -> Void)? = nil) {
        _session = State(initialValue: WorkoutSession(workout: workout))
        self.onFinish = onFinish
    }

    private var accent: Color {
        session.phase == .finished ? .green : (session.current?.interval.kind.color ?? .gray)
    }

    var body: some View {
        ZStack {
            LinearGradient(colors: [accent.opacity(0.85), accent.opacity(0.45)], startPoint: .top, endPoint: .bottom)
                .ignoresSafeArea()
                .animation(.easeInOut(duration: 0.4), value: session.currentIndex)
                .animation(.easeInOut(duration: 0.4), value: session.phase)

            VStack(spacing: 24) {
                header
                Spacer()
                if session.phase == .finished {
                    finished
                } else {
                    timer
                }
                Spacer()
                controls
            }
            .padding()
            .foregroundStyle(.white)
        }
        .task {
            session.addObserver(sound)
            session.addObserver(haptics)
            // Екран не гасне під час тренування.
            UIApplication.shared.isIdleTimerDisabled = true
            defer { UIApplication.shared.isIdleTimerDisabled = false }
            while !Task.isCancelled {
                session.tick()
                try? await Task.sleep(for: .milliseconds(100))
            }
        }
        .onChange(of: session.phase) { _, phase in
            if phase == .finished { onFinish?() }
        }
        .confirmationDialog("Завершити тренування?", isPresented: $confirmExit, titleVisibility: .visible) {
            Button("Завершити", role: .destructive) { dismiss() }
            Button("Продовжити", role: .cancel) {}
        }
    }

    // MARK: - Sections

    private var header: some View {
        VStack(spacing: 12) {
            HStack {
                Button {
                    if session.phase == .running || session.phase == .paused {
                        confirmExit = true
                    } else {
                        dismiss()
                    }
                } label: {
                    Image(systemName: "xmark")
                        .font(.headline)
                        .padding(10)
                        .background(Circle().fill(.white.opacity(0.2)))
                }
                Spacer()
                Text(session.workout.name)
                    .font(.headline)
                Spacer()
                Text(DurationFormatter.countdown(from: session.remainingTotal))
                    .font(.subheadline.monospacedDigit())
                    .frame(width: 60, alignment: .trailing)
            }
            ProgressView(value: session.totalProgress)
                .tint(.white)
        }
    }

    private var timer: some View {
        VStack(spacing: 20) {
            if let current = session.current {
                VStack(spacing: 6) {
                    Label(current.interval.kind.title.uppercased(), systemImage: current.interval.kind.symbol)
                        .font(.subheadline.weight(.bold))
                        .opacity(current.interval.name.isEmpty ? 0 : 0.85)
                    Text(current.interval.title)
                        .font(.largeTitle.weight(.bold))
                        .multilineTextAlignment(.center)
                    if let round = current.roundLabel {
                        Text(round)
                            .font(.subheadline)
                            .opacity(0.85)
                    }
                }
            }

            ZStack {
                Circle()
                    .stroke(.white.opacity(0.25), lineWidth: 18)
                Circle()
                    .trim(from: 0, to: session.phase == .idle ? 1 : 1 - session.intervalProgress)
                    .stroke(.white, style: StrokeStyle(lineWidth: 18, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                    .animation(.linear(duration: 0.1), value: session.intervalProgress)
                VStack {
                    Text(DurationFormatter.countdown(from: session.phase == .idle
                        ? session.current?.interval.duration ?? 0
                        : session.remainingInCurrent))
                        .font(.system(size: 76, weight: .bold, design: .rounded).monospacedDigit())
                        .contentTransition(.numericText(countsDown: true))
                    if session.phase == .paused {
                        Text("ПАУЗА")
                            .font(.headline)
                            .opacity(0.85)
                    }
                }
            }
            .frame(width: 270, height: 270)

            Group {
                if let next = session.next {
                    Text("Далі: \(next.interval.title) · \(DurationFormatter.string(from: next.interval.duration))")
                } else {
                    Text("Останній інтервал")
                }
            }
            .font(.headline)
            .padding(.horizontal, 16)
            .padding(.vertical, 8)
            .background(Capsule().fill(.white.opacity(0.2)))
        }
    }

    private var finished: some View {
        VStack(spacing: 16) {
            Image(systemName: "checkmark.seal.fill")
                .font(.system(size: 96))
            Text("Готово!")
                .font(.largeTitle.weight(.bold))
            Text("\(DurationFormatter.string(from: session.totalDuration)) · \(session.schedule.count) інтервалів")
                .font(.title3)
                .opacity(0.9)
        }
    }

    @ViewBuilder
    private var controls: some View {
        if session.phase == .finished {
            Button {
                dismiss()
            } label: {
                Text("Закрити")
                    .font(.headline)
                    .frame(maxWidth: .infinity)
                    .padding()
                    .background(Capsule().fill(.white))
                    .foregroundStyle(.green)
            }
        } else {
            HStack(spacing: 40) {
                Color.clear.frame(width: 64, height: 64)

                Button {
                    session.togglePause()
                } label: {
                    Image(systemName: session.phase == .running ? "pause.fill" : "play.fill")
                        .font(.system(size: 34, weight: .bold))
                        .frame(width: 92, height: 92)
                        .background(Circle().fill(.white))
                        .foregroundStyle(accent)
                }
                .accessibilityLabel(session.phase == .running ? "Пауза" : "Старт")

                Button {
                    session.skip()
                } label: {
                    Image(systemName: "forward.end.fill")
                        .font(.title2)
                        .frame(width: 64, height: 64)
                        .background(Circle().fill(.white.opacity(0.2)))
                }
                .disabled(session.phase == .idle)
                .opacity(session.phase == .idle ? 0.4 : 1)
                .accessibilityLabel("Пропустити")
            }
        }
    }
}

#Preview {
    RunWorkoutView(workout: WorkoutTemplate.demo.make())
}
