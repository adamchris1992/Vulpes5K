import SwiftUI
import UIKit

struct WorkoutPlayerView: View {
    @Environment(\.scenePhase) private var scenePhase
    @Bindable var viewModel: WorkoutViewModel
    let distanceUnit: DistanceUnit
    let zone2CeilingBPM: Int?

    @State private var endHoldProgress: CGFloat = 0
    @State private var isHoldingEnd: Bool = false
    @State private var holdTask: Task<Void, Never>?

    var body: some View {
        ZStack {
            SZTheme.background.ignoresSafeArea()

            VStack(spacing: 20) {
                topBar

                if let banner = viewModel.inclineBannerText {
                    Button {
                        viewModel.inclineBannerText = nil
                    } label: {
                        HStack(spacing: 8) {
                            Image(systemName: "arrow.up.right.circle.fill")
                            Text(banner)
                                .font(SZTheme.headline())
                            Spacer()
                            Image(systemName: "xmark")
                                .font(.caption)
                        }
                        .foregroundStyle(SZTheme.background)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 10)
                        .background(SZTheme.amber)
                        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                    }
                    .buttonStyle(.plain)
                }

                Spacer(minLength: 4)

                circularRing

                if viewModel.currentInterval.inclinePercent > 0 {
                    Text("If HR exceeds Zone 2 ceiling on an incline, reduce jog speed by 0.2–0.5 mph rather than lowering the incline.")
                        .font(SZTheme.caption())
                        .foregroundStyle(SZTheme.textSecondary)
                        .multilineTextAlignment(.center)
                }

                secondaryMetricsRow

                Spacer(minLength: 8)

                controlsSection
            }
            .padding(.horizontal, SZTheme.outerPadding)
            .padding(.vertical, 16)
        }
        .onAppear {
            UIApplication.shared.isIdleTimerDisabled = true
        }
        .onDisappear {
            UIApplication.shared.isIdleTimerDisabled = false
        }
        .onChange(of: scenePhase) { _, newPhase in
            if newPhase == .active {
                viewModel.handleAppDidBecomeActive()
            }
        }
    }

    private var topBar: some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text("WEEK \(viewModel.session.week) • SESSION \(viewModel.session.sessionNumber)")
                    .font(SZTheme.caption())
                    .foregroundStyle(SZTheme.textSecondary)
                HStack(spacing: 8) {
                    Text("TREADMILL")
                        .font(SZTheme.caption())
                        .foregroundStyle(viewModel.activePaceType.color)
                    if viewModel.session.isInclinePhase {
                        Text(String(format: "INCLINE %.1f%%", viewModel.currentInterval.inclinePercent))
                            .font(SZTheme.caption())
                            .foregroundStyle(SZTheme.amber)
                    }
                }
            }
            Spacer()
            if let ceiling = zone2CeilingBPM {
                HStack(spacing: 5) {
                    Image(systemName: "heart.fill")
                        .font(.caption)
                    Text("Zone 2 ≤ \(ceiling) BPM")
                        .font(SZTheme.caption())
                }
                .foregroundStyle(SZTheme.mint)
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .background(SZTheme.mint.opacity(0.15))
                .clipShape(Capsule())
            }
        }
    }

    private var circularRing: some View {
        let accent = viewModel.activePaceType.color
        return ZStack {
            Circle()
                .stroke(SZTheme.surfaceElevated, lineWidth: 18)

            Circle()
                .trim(from: 0, to: 1.0 - viewModel.currentIntervalProgress)
                .stroke(
                    accent,
                    style: StrokeStyle(lineWidth: 18, lineCap: .round)
                )
                .rotationEffect(.degrees(-90))
                .animation(.linear(duration: 0.05), value: viewModel.currentIntervalProgress)

            VStack(spacing: 8) {
                Text(viewModel.activePaceType.title.uppercased())
                    .font(SZTheme.caption())
                    .tracking(1.4)
                    .foregroundStyle(accent)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 5)
                    .background(accent.opacity(0.16))
                    .clipShape(Capsule())

                Text(formatTime(viewModel.currentIntervalRemaining))
                    .font(SZTheme.heroTimer(64))
                    .foregroundStyle(SZTheme.textPrimary)

                if viewModel.session.isDistanceGoal {
                    Text("\(distanceUnit.format(meters: viewModel.liveDistanceMeters)) / \(distanceUnit.format(meters: TrainingCurriculum.goal5KMeters))")
                        .font(SZTheme.caption())
                        .foregroundStyle(SZTheme.textSecondary)
                } else if viewModel.state == .paused {
                    Text("PAUSED")
                        .font(SZTheme.caption())
                        .foregroundStyle(SZTheme.amber)
                }
            }
        }
        .frame(width: 280, height: 280)
    }

    private var secondaryMetricsRow: some View {
        LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 12) {
            metricBox(
                label: "INTERVAL",
                value: "\(viewModel.currentIntervalIndex + 1) of \(viewModel.intervals.count)"
            )
            metricBox(
                label: "REMAINING",
                value: formatTime(viewModel.totalRemainingSeconds)
            )
            metricBox(
                label: "DISTANCE",
                value: distanceUnit.format(meters: viewModel.liveDistanceMeters)
            )
            metricBox(
                label: "CALORIES",
                value: "\(Int(viewModel.liveCaloriesBurned.rounded())) kcal"
            )
        }
    }

    private func metricBox(label: String, value: String) -> some View {
        VStack(spacing: 4) {
            Text(label)
                .font(SZTheme.caption())
                .foregroundStyle(SZTheme.textSecondary)
            Text(value)
                .font(SZTheme.metricValue(18))
                .foregroundStyle(SZTheme.textPrimary)
                .minimumScaleFactor(0.75)
                .lineLimit(1)
        }
        .frame(maxWidth: .infinity)
        .szCard(padding: 12)
    }

    private var controlsSection: some View {
        VStack(spacing: 12) {
            HStack(spacing: 12) {
                Button {
                    viewModel.insertThirtySecondWalk()
                } label: {
                    Label("+30s Walk", systemImage: "figure.walk")
                }
                .buttonStyle(SZSecondaryButtonStyle(tint: SZTheme.amber))

                Button {
                    viewModel.skipInterval()
                } label: {
                    Label("Skip", systemImage: "forward.fill")
                }
                .buttonStyle(SZSecondaryButtonStyle(tint: SZTheme.textPrimary))
            }

            Button {
                viewModel.togglePauseResume()
            } label: {
                Label(
                    viewModel.state == .running ? "Pause" : "Resume",
                    systemImage: viewModel.state == .running ? "pause.fill" : "play.fill"
                )
            }
            .buttonStyle(SZPrimaryButtonStyle(accent: viewModel.activePaceType.color))

            // Long-press End Workout
            ZStack(alignment: .leading) {
                RoundedRectangle(cornerRadius: SZTheme.buttonRadius, style: .continuous)
                    .fill(SZTheme.surface)

                GeometryReader { geo in
                    RoundedRectangle(cornerRadius: SZTheme.buttonRadius, style: .continuous)
                        .fill(SZTheme.danger.opacity(0.35))
                        .frame(width: geo.size.width * endHoldProgress)
                }

                HStack {
                    Spacer()
                    Image(systemName: "stop.fill")
                    Text("Hold to End Workout")
                    Spacer()
                }
                .font(SZTheme.headline())
                .foregroundStyle(SZTheme.danger)
            }
            .frame(height: 50)
            .overlay(
                RoundedRectangle(cornerRadius: SZTheme.buttonRadius, style: .continuous)
                    .strokeBorder(SZTheme.danger.opacity(0.5), lineWidth: 1)
            )
            .onLongPressGesture(minimumDuration: 1.2, pressing: { pressing in
                if pressing {
                    startEndHold()
                } else {
                    cancelEndHold()
                }
            }, perform: {
                cancelEndHold()
                viewModel.endWorkoutEarly()
            })
        }
    }

    private func startEndHold() {
        guard !isHoldingEnd else { return }
        isHoldingEnd = true
        endHoldProgress = 0
        holdTask?.cancel()
        holdTask = Task {
            let steps = 24
            for i in 1...steps {
                try? await Task.sleep(for: .milliseconds(50))
                if Task.isCancelled { return }
                endHoldProgress = CGFloat(i) / CGFloat(steps)
            }
        }
    }

    private func cancelEndHold() {
        isHoldingEnd = false
        holdTask?.cancel()
        holdTask = nil
        endHoldProgress = 0
    }

    private func formatTime(_ seconds: TimeInterval) -> String {
        let total = max(0, Int(ceil(seconds)))
        let mins = total / 60
        let secs = total % 60
        return String(format: "%02d:%02d", mins, secs)
    }
}

#Preview {
    let audio = AudioCueManager()
    let loc = LocationPedometerManager()
    let session = TrainingCurriculum.session(week: 4, sessionNumber: 2, finishStyle: .continuous)
    let vm = WorkoutViewModel(
        session: session,
        environment: .outdoor,
        finishStyle: .continuous,
        audioManager: audio,
        locationManager: loc
    )
    return WorkoutPlayerView(viewModel: vm, distanceUnit: .km, zone2CeilingBPM: 141)
}
