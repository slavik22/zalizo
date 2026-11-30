import Charts
import SwiftUI

struct StatisticsView: View {
    @Environment(TrainingHistory.self) private var history
    @Environment(ExerciseLibrary.self) private var exercises
    @State private var range: StatsRange = .quarter
    @State private var metric: SessionMetric = .volume

    var body: some View {
        NavigationStack {
            let calculator = StatisticsCalculator(sessions: history.items, muscle: { exercises.exercise(id: $0)?.muscle })
            let now = Date()
            let interval = calculator.interval(for: range, now: now)

            ScrollView {
                if calculator.isEmpty {
                    ContentUnavailableView(
                        "Ще немає даних",
                        systemImage: "chart.bar.xaxis",
                        description: Text("Завершіть перше тренування, і тут з'явиться статистика.")
                    )
                    .padding(.top, 80)
                } else {
                    VStack(spacing: 16) {
                        Picker("Період", selection: $range) {
                            ForEach(StatsRange.allCases) { Text($0.title).tag($0) }
                        }
                        .pickerStyle(.segmented)

                        SummaryGrid(
                            current: calculator.summary(in: interval),
                            previous: range == .all ? nil : calculator.summary(in: calculator.previous(interval)),
                            streak: calculator.weekStreak(now: now)
                        )

                        MetricChartCard(
                            points: calculator.series(metric, range: range, now: now),
                            metric: $metric,
                            bucket: range.bucket
                        )

                        ActivityHeatmap(days: calculator.dailyActivity(weeks: 17, now: now))

                        MuscleDistributionCard(shares: calculator.muscleDistribution(in: interval))

                        RecordsCard(events: calculator.recentRecords(limit: 5))

                        TopExercisesCard(items: calculator.topExercises(in: interval, limit: 5))
                    }
                    .padding()
                }
            }
            .background(Color(.systemGroupedBackground))
            .navigationTitle("Статистика")
        }
    }
}

// MARK: - Картка

private struct Card<Content: View>: View {
    var title: String?
    var trailing: String?
    @ViewBuilder var content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            if let title {
                HStack {
                    Text(title).font(.headline)
                    Spacer()
                    if let trailing {
                        Text(trailing).font(.subheadline).foregroundStyle(.secondary)
                    }
                }
            }
            content
        }
        .padding()
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 20, style: .continuous).fill(Color(.secondarySystemGroupedBackground)))
    }
}

// MARK: - Підсумки

private struct SummaryGrid: View {
    let current: StatsSummary
    let previous: StatsSummary?
    let streak: Int

    var body: some View {
        LazyVGrid(columns: [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)], spacing: 12) {
            StatTile(
                title: "Тренування", value: "\(current.sessions)", icon: "dumbbell.fill", tint: .blue,
                change: previous.flatMap { StatsSummary.change(Double(current.sessions), Double($0.sessions)) }
            )
            StatTile(
                title: "Об'єм", value: WeightFormatter.volume(current.volume), icon: "scalemass.fill", tint: .purple,
                change: previous.flatMap { StatsSummary.change(current.volume, $0.volume) }
            )
            StatTile(
                title: "Час у залі", value: DurationFormatter.hoursMinutes(current.duration), icon: "clock.fill", tint: .teal,
                change: previous.flatMap { StatsSummary.change(current.duration, $0.duration) }
            )
            StatTile(
                title: "Серія", value: Plural.uk(streak, "тиждень", "тижні", "тижнів"), icon: "flame.fill", tint: .orange,
                change: nil, footnote: "поспіль із тренуваннями"
            )
        }
    }
}

private struct StatTile: View {
    let title: String
    let value: String
    let icon: String
    let tint: Color
    let change: Double?
    var footnote: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Image(systemName: icon)
                    .font(.subheadline)
                    .foregroundStyle(tint)
                    .frame(width: 30, height: 30)
                    .background(Circle().fill(tint.opacity(0.15)))
                Spacer()
                if let change {
                    ChangeBadge(change: change)
                }
            }
            Text(value)
                .font(.title3.bold())
                .monospacedDigit()
                .lineLimit(1)
                .minimumScaleFactor(0.7)
            Text(footnote ?? title)
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .padding()
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 18, style: .continuous).fill(Color(.secondarySystemGroupedBackground)))
    }
}

private struct ChangeBadge: View {
    let change: Double

    var body: some View {
        let isUp = change >= 0
        Label("\(Int((abs(change) * 100).rounded()))%", systemImage: isUp ? "arrow.up.right" : "arrow.down.right")
            .font(.caption.weight(.semibold))
            .foregroundStyle(isUp ? .green : .red)
            .padding(.horizontal, 6)
            .padding(.vertical, 3)
            .background(Capsule().fill((isUp ? Color.green : Color.red).opacity(0.12)))
    }
}

// MARK: - Графік метрики

private struct MetricChartCard: View {
    let points: [MetricPoint]
    @Binding var metric: SessionMetric
    let bucket: Calendar.Component
    @State private var selectedDate: Date?

    var body: some View {
        let total = points.reduce(0) { $0 + $1.value }
        let average = points.isEmpty ? 0 : total / Double(points.count)
        let selected = selectedDate.flatMap { date in
            points.min { abs($0.date.timeIntervalSince(date)) < abs($1.date.timeIntervalSince(date)) }
        }

        Card {
            MetricChips(metrics: [.volume, .sessions, .sets, .duration, .reps], selection: $metric)

            VStack(alignment: .leading, spacing: 2) {
                Text(selected.map(periodTitle) ?? "Усього за період")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Text(metric.format(selected?.value ?? total))
                    .font(.title.bold())
                    .monospacedDigit()
                    .contentTransition(.numericText())
            }

            Chart {
                ForEach(points) { point in
                    BarMark(
                        x: .value("Період", point.date, unit: bucket),
                        y: .value(metric.title, point.value)
                    )
                    .foregroundStyle(
                        selected == nil || selected == point
                            ? AnyShapeStyle(LinearGradient(colors: [.blue, .cyan], startPoint: .bottom, endPoint: .top))
                            : AnyShapeStyle(Color.blue.opacity(0.25))
                    )
                    .cornerRadius(5)
                }
                if average > 0 {
                    RuleMark(y: .value("Середнє", average))
                        .lineStyle(StrokeStyle(lineWidth: 1, dash: [4, 3]))
                        .foregroundStyle(.secondary)
                        .annotation(position: .top, alignment: .leading) {
                            Text("сер. \(metric.format(average))")
                                .font(.caption2)
                                .foregroundStyle(.secondary)
                        }
                }
            }
            .chartXSelection(value: $selectedDate)
            .chartYAxis { AxisMarks(values: .automatic(desiredCount: 4)) }
            .frame(height: 210)
            .animation(.easeInOut, value: metric)
        }
    }

    private func periodTitle(_ point: MetricPoint) -> String {
        bucket == .month
            ? point.date.formatted(.dateTime.month(.wide).year())
            : "Тиждень з \(point.date.formatted(.dateTime.day().month()))"
    }
}

struct MetricChips: View {
    let metrics: [SessionMetric]
    @Binding var selection: SessionMetric

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(metrics) { metric in
                    Button {
                        withAnimation { selection = metric }
                    } label: {
                        Text(metric.title)
                            .font(.subheadline.weight(.medium))
                            .padding(.horizontal, 14)
                            .padding(.vertical, 7)
                            .background(Capsule().fill(selection == metric ? AnyShapeStyle(.tint) : AnyShapeStyle(Color(.tertiarySystemFill))))
                            .foregroundStyle(selection == metric ? .white : .primary)
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }
}

// MARK: - Теплова карта

private struct ActivityHeatmap: View {
    let days: [DayActivity]

    var body: some View {
        let maxVolume = max(days.map(\.volume).max() ?? 0, 1)
        let weeks = stride(from: 0, to: days.count, by: 7).map { Array(days[$0..<min($0 + 7, days.count)]) }
        let activeDays = days.filter { $0.sessions > 0 }.count

        Card(title: "Активність", trailing: "\(Plural.uk(activeDays, "день", "дні", "днів")) за \(weeks.count) тижнів") {
            HStack(alignment: .top, spacing: 4) {
                VStack(spacing: 4) {
                    ForEach(Array((weeks.first ?? []).enumerated()), id: \.offset) { index, day in
                        Text(index % 2 == 0 ? day.date.formatted(.dateTime.weekday(.short)) : "")
                            .font(.system(size: 9))
                            .foregroundStyle(.secondary)
                            .frame(width: 16, alignment: .leading)
                            .frame(maxHeight: .infinity)
                    }
                }
                ForEach(weeks.indices, id: \.self) { index in
                    VStack(spacing: 4) {
                        ForEach(weeks[index]) { day in
                            RoundedRectangle(cornerRadius: 3, style: .continuous)
                                .fill(color(for: day, maxVolume: maxVolume))
                                .aspectRatio(1, contentMode: .fit)
                        }
                    }
                    .frame(maxWidth: .infinity)
                }
            }
            .fixedSize(horizontal: false, vertical: true)

            HStack(spacing: 4) {
                Spacer()
                Text("менше").font(.caption2).foregroundStyle(.secondary)
                ForEach([0.0, 0.25, 0.5, 0.75, 1.0], id: \.self) { level in
                    RoundedRectangle(cornerRadius: 2)
                        .fill(level == 0 ? Color(.tertiarySystemFill) : Color.green.opacity(0.3 + 0.7 * level))
                        .frame(width: 10, height: 10)
                }
                Text("більше").font(.caption2).foregroundStyle(.secondary)
            }
        }
    }

    private func color(for day: DayActivity, maxVolume: Double) -> Color {
        if day.isFuture { return .clear }
        guard day.sessions > 0 else { return Color(.tertiarySystemFill) }
        return Color.green.opacity(0.3 + 0.7 * min(1, day.volume / maxVolume))
    }
}

// MARK: - М'язи

private struct MuscleDistributionCard: View {
    let shares: [MuscleShare]

    var body: some View {
        let total = shares.reduce(0) { $0 + $1.sets }
        Card(title: "Групи м'язів", trailing: "за підходами") {
            if shares.isEmpty {
                Text("Немає даних за період").foregroundStyle(.secondary)
            } else {
                HStack(alignment: .center, spacing: 20) {
                    Chart(shares) { share in
                        SectorMark(
                            angle: .value("Підходи", share.sets),
                            innerRadius: .ratio(0.62),
                            angularInset: 1.5
                        )
                        .cornerRadius(3)
                        .foregroundStyle(share.muscle.color)
                    }
                    .chartLegend(.hidden)
                    .frame(width: 130, height: 130)
                    .overlay {
                        VStack(spacing: 0) {
                            Text("\(total)").font(.title2.bold())
                            Text("підходів").font(.caption2).foregroundStyle(.secondary)
                        }
                    }

                    VStack(alignment: .leading, spacing: 8) {
                        ForEach(shares.prefix(6)) { share in
                            HStack(spacing: 8) {
                                Circle().fill(share.muscle.color).frame(width: 8, height: 8)
                                Text(share.muscle.title).font(.subheadline).lineLimit(1)
                                Spacer(minLength: 4)
                                Text("\(Int((share.fraction * 100).rounded()))%")
                                    .font(.subheadline.weight(.semibold))
                                    .monospacedDigit()
                            }
                        }
                    }
                }
            }
        }
    }
}

// MARK: - Рекорди

private struct RecordsCard: View {
    let events: [RecordEvent]

    var body: some View {
        Card(title: "Останні рекорди") {
            if events.isEmpty {
                Text("Рекорди з'являться, коли ви перевершите попередні результати.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
            ForEach(events) { event in
                HStack(spacing: 12) {
                    Image(systemName: "trophy.fill")
                        .foregroundStyle(.yellow)
                        .frame(width: 34, height: 34)
                        .background(Circle().fill(Color.yellow.opacity(0.15)))
                    VStack(alignment: .leading, spacing: 2) {
                        Text(event.record.exerciseName).font(.subheadline.weight(.semibold))
                        Text("\(event.record.title) · \(event.date.formatted(.relative(presentation: .named)))")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                    Text(event.record.value)
                        .font(.subheadline.bold())
                        .monospacedDigit()
                }
            }
        }
    }
}

// MARK: - Топ вправ

private struct TopExercisesCard: View {
    @Environment(ExerciseLibrary.self) private var library
    let items: [ExerciseUsage]

    var body: some View {
        Card(title: "Найчастіші вправи") {
            ForEach(items) { item in
                let strategy = item.tracking.strategy
                HStack(spacing: 12) {
                    ExerciseBadge(exercise: library.exercise(id: item.exerciseID), size: 44)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(item.name).font(.subheadline.weight(.semibold)).lineLimit(1)
                        Text("\(Plural.uk(item.sets, "підхід", "підходи", "підходів")) · \(Plural.uk(item.sessions, "тренування", "тренування", "тренувань"))")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                    if item.trend.count > 1 {
                        Chart(item.trend) { point in
                            LineMark(x: .value("Дата", point.date), y: .value("Результат", point.value))
                                .interpolationMethod(.catmullRom)
                                .foregroundStyle(.green)
                        }
                        .chartXAxis(.hidden)
                        .chartYAxis(.hidden)
                        .chartYScale(domain: .automatic(includesZero: false))
                        .frame(width: 60, height: 28)
                    }
                    if let best = item.trend.map(\.value).max() {
                        Text(strategy.formatScore(best))
                            .font(.caption.weight(.semibold))
                            .monospacedDigit()
                            .frame(width: 64, alignment: .trailing)
                    }
                }
            }
        }
    }
}

// MARK: - Прогрес програми (як у шапці екрана програми)

struct ProgramProgressCard: View {
    let points: [MetricPoint]
    @Binding var metric: SessionMetric
    @State private var selectedDate: Date?

    var body: some View {
        let selected = selectedDate.flatMap { date in
            points.min { abs($0.date.timeIntervalSince(date)) < abs($1.date.timeIntervalSince(date)) }
        } ?? points.last

        VStack(alignment: .leading, spacing: 12) {
            if let selected {
                VStack(alignment: .leading, spacing: 2) {
                    Text(metric.format(selected.value))
                        .font(.title2.bold())
                        .monospacedDigit()
                        .contentTransition(.numericText())
                    Text(selected.date.formatted(date: .abbreviated, time: .omitted))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }

            Chart(points) { point in
                AreaMark(x: .value("Дата", point.date), y: .value(metric.title, point.value))
                    .interpolationMethod(.monotone)
                    .foregroundStyle(LinearGradient(colors: [.blue.opacity(0.3), .blue.opacity(0.02)], startPoint: .top, endPoint: .bottom))
                LineMark(x: .value("Дата", point.date), y: .value(metric.title, point.value))
                    .interpolationMethod(.monotone)
                    .foregroundStyle(.blue)
                    .lineStyle(StrokeStyle(lineWidth: 2.5))
                PointMark(x: .value("Дата", point.date), y: .value(metric.title, point.value))
                    .foregroundStyle(.blue)
                    .symbolSize(point == selected ? 90 : 25)
            }
            .chartXSelection(value: $selectedDate)
            .chartYScale(domain: .automatic(includesZero: false))
            .chartYAxis { AxisMarks(values: .automatic(desiredCount: 3)) }
            .frame(height: 170)

            MetricChips(metrics: [.volume, .reps, .duration], selection: $metric)
        }
        .padding(.vertical, 6)
    }
}
