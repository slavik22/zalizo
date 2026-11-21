import SwiftUI

struct RootView: View {
    @Environment(TrainingRecorder.self) private var recorder

    var body: some View {
        @Bindable var recorder = recorder

        TabView {
            Tab("Тренування", systemImage: "dumbbell.fill") {
                ProgramListView()
            }
            Tab("Історія", systemImage: "clock.arrow.circlepath") {
                HistoryView()
            }
            Tab("Статистика", systemImage: "chart.bar.xaxis") {
                StatisticsView()
            }
            Tab("Вправи", systemImage: "figure.strengthtraining.traditional") {
                ExerciseListView()
            }
            Tab("Таймери", systemImage: "timer") {
                WorkoutListView()
            }
        }
        .fullScreenCover(isPresented: $recorder.isPresented) {
            ActiveSessionView()
        }
        .sheet(item: $recorder.summary) { summary in
            SessionSummaryView(summary: summary)
        }
        .task {
            // Таймер відпочинку тікає, навіть коли екран тренування згорнуто.
            while !Task.isCancelled {
                recorder.restTimer.tick()
                try? await Task.sleep(for: .milliseconds(200))
            }
        }
    }
}
