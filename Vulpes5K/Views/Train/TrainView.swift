import SwiftData
import SwiftUI

struct TrainView: View {
    @Bindable var settings: UserSettings
    let onStartWorkout: (SessionTemplate, WorkoutEnvironment) -> Void

    @State private var selectedEnvironment: WorkoutEnvironment = .outdoor

    private var currentTemplate: SessionTemplate {
        TrainingCurriculum.session(
            week: settings.currentWeek,
            sessionNumber: settings.currentSession,
            finishStyle: settings.finishStyle
        )
    }

    private var estimatedSessionCalories: Int {
        let kcal = CalorieCalculator.estimatedCalories(
            for: currentTemplate.intervals,
            walkSpeedKph: settings.walkSpeedKph,
            jogSpeedKph: settings.jogSpeedKph,
            weightKg: settings.weightKg,
            heightCm: settings.heightCm,
            age: settings.userAge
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
                        environmentToggle
                        startButton
                    }
                    .padding(.horizontal, SZTheme.outerPadding)
                    .padding(.vertical, 16)
                }
            }
            .navigationBarHidden(true)
            .onAppear {
                selectedEnvironment = settings.preferredEnvironment
            }
        }
    }

    private var headerSection: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("WEEK \(settings.currentWeek) • SESSION \(settings.currentSession) OF 3")
                .font(SZTheme.caption())
                .tracking(1.2)
                .foregroundStyle(SZTheme.mint)

            Text("Today's Session")
                .font(SZTheme.title(28))
                .foregroundStyle(SZTheme.textPrimary)
        }
    }

    private var phaseProgressBar: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 4) {
                ForEach(1...12, id: \.self) { week in
                    Capsule()
                        .fill(week <= settings.currentWeek ? phaseColor(for: week) : SZTheme.border)
                        .frame(height: 6)
                }
            }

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
                        Text(currentTemplate.isDistanceGoal ? "5.0 km" : formattedMinutes(currentTemplate.totalDurationSeconds))
                            .font(SZTheme.metricValue(22))
                            .foregroundStyle(SZTheme.textPrimary)
                        Text(currentTemplate.isDistanceGoal ? "GOAL" : "TOTAL")
                            .font(SZTheme.caption())
                            .foregroundStyle(SZTheme.textSecondary)
                    }
                }
            }

            // Proportional horizontal interval timeline bar
            IntervalTimelineBar(intervals: currentTemplate.intervals)

            // Legend & Zone 2 Cap
            HStack(spacing: 14) {
                legendDot(color: IntervalType.warmUp.color, label: "Warm/Cool")
                legendDot(color: IntervalType.jog.color, label: "Jog")
                legendDot(color: IntervalType.walk.color, label: "Walk")
                Spacer()
                if let ceiling = TrainingCurriculum.zone2CeilingBPM(age: settings.userAge) {
                    Text("≤ \(ceiling) BPM")
                        .font(SZTheme.caption())
                        .foregroundStyle(SZTheme.mint)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(SZTheme.mint.opacity(0.15))
                        .clipShape(Capsule())
                }
            }

            Divider()
                .overlay(SZTheme.border)

            HStack(spacing: 8) {
                Image(systemName: "figure.strengthtraining.functional")
                    .foregroundStyle(SZTheme.violet)
                Text("Includes 5-min post-run lower-leg strength routine")
                    .font(SZTheme.body())
                    .foregroundStyle(SZTheme.textSecondary)
            }
        }
        .szCard()
    }

    private var environmentToggle: some View {
        HStack(spacing: 8) {
            ForEach(WorkoutEnvironment.allCases, id: \.self) { env in
                Button {
                    selectedEnvironment = env
                    settings.preferredEnvironment = env
                } label: {
                    HStack(spacing: 8) {
                        Image(systemName: env.icon)
                        Text(env.title)
                    }
                    .font(SZTheme.headline())
                    .foregroundStyle(selectedEnvironment == env ? SZTheme.background : SZTheme.textSecondary)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 12)
                    .background(selectedEnvironment == env ? SZTheme.textPrimary : SZTheme.surface)
                    .clipShape(RoundedRectangle(cornerRadius: SZTheme.buttonRadius, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: SZTheme.buttonRadius, style: .continuous)
                            .strokeBorder(SZTheme.border, lineWidth: selectedEnvironment == env ? 0 : 1)
                    )
                }
                .buttonStyle(.plain)
            }
        }
    }

    private var startButton: some View {
        Button {
            onStartWorkout(currentTemplate, selectedEnvironment)
        } label: {
            Label("Start Workout", systemImage: "play.fill")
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

    private func phaseColor(for week: Int) -> Color {
        switch week {
        case 1...3: return SZTheme.iceBlue
        case 4...6: return SZTheme.mint
        case 7...9: return SZTheme.amber
        default: return SZTheme.violet
        }
    }

    private func formattedMinutes(_ seconds: Int) -> String {
        "\(seconds / 60) min"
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
        settings: UserSettings(hasCompletedOnboarding: true, currentWeek: 4, currentSession: 2),
        onStartWorkout: { _, _ in }
    )
    .modelContainer(PreviewSampleData.container)
}
