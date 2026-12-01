import SwiftData
import SwiftUI

struct StrideProgressView: View {
    @Query(sort: \WorkoutSession.date, order: .reverse) private var sessions: [WorkoutSession]
    let settings: UserSettings

    private var totalDistanceMeters: Double {
        sessions.reduce(0) { $0 + $1.distanceMeters }
    }

    private var strengthCompliancePercent: Int {
        guard !sessions.isEmpty else { return 0 }
        let completed = sessions.filter(\.strengthCompleted).count
        return Int((Double(completed) / Double(sessions.count) * 100.0).rounded())
    }

    private var projected5KTimeFormatted: String? {
        let jogSessions = sessions.prefix(6).filter { $0.jogDistanceMeters >= 200 && $0.jogDurationSeconds >= 60 }
        let totalJogDist = jogSessions.reduce(0.0) { $0 + $1.jogDistanceMeters }
        let totalJogDur = jogSessions.reduce(0) { $0 + $1.jogDurationSeconds }
        guard totalJogDist > 0 else { return nil }
        let secondsPerMeter = Double(totalJogDur) / totalJogDist
        let projectedSeconds = Int((secondsPerMeter * 5000.0).rounded())
        let mins = projectedSeconds / 60
        let secs = projectedSeconds % 60
        return String(format: "%d:%02d", mins, secs)
    }

    var body: some View {
        NavigationStack {
            ZStack {
                SZTheme.background.ignoresSafeArea()

                ScrollView {
                    VStack(alignment: .leading, spacing: 20) {
                        Text("Progress")
                            .font(SZTheme.title(28))
                            .foregroundStyle(SZTheme.textPrimary)

                        projectionCard
                        statsGrid
                        shoeMileageCard
                        historySection
                    }
                    .padding(.horizontal, SZTheme.outerPadding)
                    .padding(.vertical, 16)
                }
            }
            .navigationBarHidden(true)
        }
    }

    private var projectionCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("5K FINISH PROJECTION")
                .font(SZTheme.caption())
                .foregroundStyle(SZTheme.mint)

            if let projected = projected5KTimeFormatted {
                Text(projected)
                    .font(SZTheme.heroTimer(44))
                    .foregroundStyle(SZTheme.textPrimary)
                Text("Estimated 5.0 km finish time based on your rolling average jog pace.")
                    .font(SZTheme.body())
                    .foregroundStyle(SZTheme.textSecondary)
            } else {
                Text("--:--")
                    .font(SZTheme.heroTimer(44))
                    .foregroundStyle(SZTheme.textSecondary)
                Text("Complete a session with tracked jog intervals to project your 5.0 km finish time.")
                    .font(SZTheme.body())
                    .foregroundStyle(SZTheme.textSecondary)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .szCard()
    }

    private var statsGrid: some View {
        LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 12) {
            statTile(
                title: "TOTAL DISTANCE",
                value: settings.distanceUnit.format(meters: totalDistanceMeters),
                accent: SZTheme.iceBlue
            )
            statTile(
                title: "SESSIONS",
                value: "\(sessions.count)",
                accent: SZTheme.mint
            )
            statTile(
                title: "STRENGTH",
                value: "\(strengthCompliancePercent)%",
                accent: SZTheme.violet
            )
            statTile(
                title: "CURRENT WEEK",
                value: "Week \(settings.currentWeek)",
                accent: SZTheme.amber
            )
        }
    }

    private func statTile(title: String, value: String, accent: Color) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title)
                .font(SZTheme.caption())
                .foregroundStyle(accent)
            Text(value)
                .font(SZTheme.metricValue(24))
                .foregroundStyle(SZTheme.textPrimary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .szCard()
    }

    private var shoeMileageCard: some View {
        let ratio = min(1.0, totalDistanceMeters / max(1.0, settings.shoeMileageThresholdMeters))
        return VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("SHOE MILEAGE")
                    .font(SZTheme.caption())
                    .foregroundStyle(SZTheme.textSecondary)
                Spacer()
                Text("\(settings.distanceUnit.format(meters: totalDistanceMeters)) / \(settings.distanceUnit.format(meters: settings.shoeMileageThresholdMeters))")
                    .font(SZTheme.caption())
                    .foregroundStyle(SZTheme.textPrimary)
            }

            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule()
                        .fill(SZTheme.surfaceElevated)
                    Capsule()
                        .fill(ratio > 0.85 ? SZTheme.amber : SZTheme.iceBlue)
                        .frame(width: geo.size.width * ratio)
                }
            }
            .frame(height: 8)
        }
        .szCard()
    }

    private var historySection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("SESSION HISTORY")
                .font(SZTheme.caption())
                .foregroundStyle(SZTheme.textSecondary)

            if sessions.isEmpty {
                Text("No workouts logged yet. Start Today's Session to begin.")
                    .font(SZTheme.body())
                    .foregroundStyle(SZTheme.textSecondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .szCard()
            } else {
                ForEach(sessions) { item in
                    HStack {
                        VStack(alignment: .leading, spacing: 4) {
                            Text("Week \(item.week) • Session \(item.sessionNumber)")
                                .font(SZTheme.headline())
                                .foregroundStyle(SZTheme.textPrimary)
                            Text("\(item.date.formatted(date: .abbreviated, time: .omitted)) • \(item.environment.title)")
                                .font(SZTheme.caption())
                                .foregroundStyle(SZTheme.textSecondary)
                        }
                        Spacer()
                        VStack(alignment: .trailing, spacing: 4) {
                            Text(settings.distanceUnit.format(meters: item.distanceMeters))
                                .font(SZTheme.metricValue(16))
                                .foregroundStyle(SZTheme.textPrimary)
                            HStack(spacing: 6) {
                                if item.caloriesBurned > 0 {
                                    Text("\(Int(item.caloriesBurned.rounded())) kcal")
                                        .font(SZTheme.caption())
                                        .foregroundStyle(SZTheme.iceBlue)
                                }
                                Text("RPE \(item.rpe)")
                                    .font(SZTheme.caption())
                                    .foregroundStyle(item.rpe >= 8 ? SZTheme.amber : SZTheme.mint)
                                if item.strengthCompleted {
                                    Image(systemName: "checkmark.shield.fill")
                                        .font(.caption)
                                        .foregroundStyle(SZTheme.violet)
                                }
                            }
                        }
                    }
                    .szCard(padding: 14)
                }
            }
        }
    }
}

#Preview {
    StrideProgressView(settings: UserSettings(hasCompletedOnboarding: true, currentWeek: 4, currentSession: 2))
        .modelContainer(PreviewSampleData.container)
}
