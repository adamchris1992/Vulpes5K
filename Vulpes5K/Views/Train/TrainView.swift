import SwiftData
import SwiftUI

struct TrainView: View {
    @Bindable var settings: UserSettings
    let onStartWorkout: (SessionTemplate, WorkoutEnvironment) -> Void

    @State private var selectedEnvironment: WorkoutEnvironment = .outdoor

    private var currentTemplate: SessionTemplate {
        TrainingCurriculum.session(day: settings.currentDay)
    }

    private var estimatedSessionCalories: Int {
        let kcal = CalorieCalculator.estimatedCalories(
            for: currentTemplate.intervals,
            finishStyle: currentTemplate.isInclinePhase ? .continuous : settings.finishStyle,
            walkSpeedKph: settings.walkSpeedKph,
            jogSpeedKph: currentTemplate.isInclinePhase ? TrainingCurriculum.inclineSpeedKph : settings.jogSpeedKph,
            weightKg: settings.weightKg,
            heightCm: settings.heightCm,
            age: settings.userAge,
            sex: settings.biologicalSex
        )
        return Int(kcal.rounded())
    }

    var body: some View {
        NavigationStack {
            ZStack {
                SZTheme.background.ignoresSafeArea()

                ScrollView {
                    VStack(alignment: .leading, spacing: 20) {
                        headerSection
                        phaseProgressBar

                        if settings.extraRestRecommended {
                            extraRestBanner
                        }

                        heroSessionCard
                        startButton
                    }
                    .padding(.horizontal, SZTheme.outerPadding)
                    .padding(.vertical, 16)
                }
            }
            .navigationBarHidden(true)
            .onAppear {
                selectedEnvironment = .treadmill
                settings.preferredEnvironment = .treadmill
            }
        }
    }

    private var headerSection: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("DAY \(settings.currentDay) OF \(TrainingCurriculum.totalDays)")
                .font(SZTheme.caption())
                .tracking(1.2)
                .foregroundStyle(SZTheme.mint)

            Text("Today's Session")
                .font(SZTheme.title(28))
                .foregroundStyle(SZTheme.textPrimary)
        }
    }

    private var phaseProgressBar: some View {
        let ratio = min(1.0, max(0.0, Double(settings.currentDay) / Double(TrainingCurriculum.totalDays)))
        return VStack(alignment: .leading, spacing: 8) {
            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule()
                        .fill(SZTheme.border)
                    Capsule()
                        .fill(phaseColor(for: settings.currentDay))
                        .frame(width: max(8, geo.size.width * ratio))
                }
            }
            .frame(height: 6)

            HStack {
                Text(currentTemplate.phase.numberLabel.uppercased())
                    .font(SZTheme.caption())
                    .foregroundStyle(SZTheme.textSecondary)
                Spacer()
                Text(currentTemplate.phase.rawValue)
                    .font(SZTheme.caption())
                    .foregroundStyle(SZTheme.textPrimary)
            }
        }
        .szCard(padding: 14)
    }

    private var extraRestBanner: some View {
        HStack(spacing: 12) {
            Image(systemName: "exclamationmark.triangle.fill")
                .foregroundStyle(SZTheme.amber)
            VStack(alignment: .leading, spacing: 2) {
                Text("Extra Rest Recommended")
                    .font(SZTheme.headline())
                    .foregroundStyle(SZTheme.textPrimary)
                Text("You reported sharp pain last session. Consider taking an extra rest day before starting.")
                    .font(SZTheme.body())
                    .foregroundStyle(SZTheme.textSecondary)
            }
        }
        .szCard()
    }

    private var heroSessionCard: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(currentTemplate.phase.rawValue)
                        .font(SZTheme.caption())
                        .foregroundStyle(SZTheme.iceBlue)
                    Text(currentTemplate.summary)
                        .font(SZTheme.title(22))
                        .foregroundStyle(SZTheme.textPrimary)
                }
                Spacer()
                HStack(spacing: 16) {
                    VStack(alignment: .trailing, spacing: 2) {
                        Text("~\(estimatedSessionCalories) kcal")
                            .font(SZTheme.metricValue(18))
                            .foregroundStyle(SZTheme.iceBlue)
                        Text("EST. BURN")
                            .font(SZTheme.caption())
                            .foregroundStyle(SZTheme.textSecondary)
                    }
                    VStack(alignment: .trailing, spacing: 2) {
                        Text(currentTemplate.isDistanceGoal ? "5.0 km" : formattedMinutes(currentTemplate.activeDurationSeconds))
                            .font(SZTheme.metricValue(22))
                            .foregroundStyle(SZTheme.textPrimary)
                        Text(currentTemplate.isDistanceGoal ? "GOAL" : "ACTIVE")
                            .font(SZTheme.caption())
                            .foregroundStyle(SZTheme.textSecondary)
                    }
                }
            }

            // Proportional horizontal interval timeline bar
            IntervalTimelineBar(intervals: currentTemplate.intervals)

            // Legend
            HStack(spacing: 14) {
                legendDot(color: IntervalType.warmUp.color, label: "Warm/Cool")
                legendDot(color: IntervalType.jog.color, label: "Jog")
                legendDot(color: IntervalType.walk.color, label: "Walk")
                Spacer()
                Text("Est. \(settings.distanceUnit.format(meters: currentTemplate.estimatedDistanceKm * 1000))")
                    .font(SZTheme.caption())
                    .foregroundStyle(SZTheme.textSecondary)
            }

            if currentTemplate.isInclinePhase {
                Divider()
                    .overlay(SZTheme.border)

                HStack(alignment: .top, spacing: 8) {
                    Image(systemName: "arrow.up.right")
                        .foregroundStyle(SZTheme.amber)
                    Text("If effort feels too high on an incline, reduce jog speed by 0.2–0.5 mph rather than lowering the incline.")
                        .font(SZTheme.caption())
                        .foregroundStyle(SZTheme.textSecondary)
                }
            }
        }
        .szCard()
    }

    private var startButton: some View {
        Button {
            onStartWorkout(currentTemplate, .treadmill)
        } label: {
            Label("Start Treadmill Session", systemImage: "play.fill")
        }
        .buttonStyle(SZPrimaryButtonStyle(accent: SZTheme.mint))
    }

    private func legendDot(color: Color, label: String) -> some View {
        HStack(spacing: 5) {
            Circle()
                .fill(color)
                .frame(width: 8, height: 8)
            Text(label)
                .font(SZTheme.caption())
                .foregroundStyle(SZTheme.textSecondary)
        }
    }

    private func phaseColor(for day: Int) -> Color {
        switch day {
        case 1...9: return SZTheme.iceBlue
        case 10...18: return SZTheme.mint
        case 19...27: return SZTheme.amber
        case 28...36: return SZTheme.violet
        default: return SZTheme.danger
        }
    }

    private func formattedMinutes(_ seconds: Int) -> String {
        let mins = seconds / 60
        let secs = seconds % 60
        return String(format: "%d:%02d", mins, secs)
    }
}

struct IntervalTimelineBar: View {
    let intervals: [WorkoutInterval]

    var body: some View {
        let total = max(1, intervals.reduce(0) { $0 + $1.durationSeconds })
        GeometryReader { geo in
            HStack(spacing: 2) {
                ForEach(intervals) { interval in
                    let fraction = CGFloat(interval.durationSeconds) / CGFloat(total)
                    RoundedRectangle(cornerRadius: 3, style: .continuous)
                        .fill(interval.type.color)
                        .frame(width: max(3, (geo.size.width - CGFloat(intervals.count - 1) * 2) * fraction))
                }
            }
        }
        .frame(height: 12)
    }
}

#Preview {
    TrainView(
        settings: UserSettings(hasCompletedOnboarding: true, currentDay: 6),
        onStartWorkout: { _, _ in }
    )
    .modelContainer(PreviewSampleData.container)
}
