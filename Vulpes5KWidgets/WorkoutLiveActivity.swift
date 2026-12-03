import ActivityKit
import SwiftUI
import WidgetKit

struct WorkoutLiveActivity: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: WorkoutActivityAttributes.self) { context in
            // Lock Screen / Banner presentation
            lockScreenView(context: context)
                .activityBackgroundTint(Color(red: 10 / 255, green: 11 / 255, blue: 14 / 255))
                .activitySystemActionForegroundColor(context.state.accentColor)
        } dynamicIsland: { context in
            let accent = context.state.accentColor
            return DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {
                    HStack(spacing: 6) {
                        Image(systemName: context.state.symbolName)
                            .foregroundStyle(accent)
                        Text(context.state.intervalTitle.uppercased())
                            .font(.system(size: 13, weight: .bold, design: .rounded))
                            .foregroundStyle(accent)
                    }
                    .padding(.leading, 4)
                }

                DynamicIslandExpandedRegion(.trailing) {
                    countdownText(state: context.state, fontSize: 22)
                        .foregroundStyle(accent)
                        .padding(.trailing, 4)
                }

                DynamicIslandExpandedRegion(.bottom) {
                    VStack(spacing: 8) {
                        if context.state.isPaused {
                            Text("PAUSED • Interval \(context.state.intervalIndex + 1) of \(context.state.totalIntervals)")
                                .font(.system(size: 12, weight: .semibold, design: .rounded))
                                .foregroundStyle(.secondary)
                        } else {
                            ProgressView(
                                timerInterval: context.state.intervalStartDate...context.state.intervalEndDate,
                                countsDown: true
                            ) {
                                EmptyView()
                            } currentValueLabel: {
                                EmptyView()
                            }
                            .tint(accent)

                            HStack {
                                Text("Week \(context.attributes.week) • Session \(context.attributes.sessionNumber)")
                                Spacer()
                                Text("Interval \(context.state.intervalIndex + 1) of \(context.state.totalIntervals)")
                            }
                            .font(.system(size: 11, weight: .medium, design: .rounded))
                            .foregroundStyle(.secondary)
                        }
                    }
                    .padding(.horizontal, 4)
                    .padding(.bottom, 4)
                }
            } compactLeading: {
                Image(systemName: context.state.symbolName)
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(accent)
            } compactTrailing: {
                countdownText(state: context.state, fontSize: 13)
                    .foregroundStyle(accent)
                    .frame(minWidth: 38)
            } minimal: {
                Image(systemName: context.state.symbolName)
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(accent)
            }
            .keylineTint(accent)
        }
    }

    @ViewBuilder
    private func lockScreenView(context: ActivityViewContext<WorkoutActivityAttributes>) -> some View {
        let accent = context.state.accentColor
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .center) {
                HStack(spacing: 6) {
                    Circle()
                        .fill(accent)
                        .frame(width: 8, height: 8)
                    Text(context.state.intervalTitle.uppercased())
                        .font(.system(size: 13, weight: .bold, design: .rounded))
                        .foregroundStyle(accent)
                }

                Spacer()

                Text("Interval \(context.state.intervalIndex + 1) of \(context.state.totalIntervals)")
                    .font(.system(size: 12, weight: .medium, design: .rounded))
                    .foregroundStyle(Color(white: 0.65))
            }

            HStack(alignment: .firstTextBaseline) {
                countdownText(state: context.state, fontSize: 34)
                    .foregroundStyle(.white)

                Spacer()

                if context.state.isPaused {
                    Text("PAUSED")
                        .font(.system(size: 12, weight: .bold, design: .rounded))
                        .foregroundStyle(Color(red: 245 / 255, green: 158 / 255, blue: 11 / 255))
                } else {
                    Text("Week \(context.attributes.week) • S\(context.attributes.sessionNumber)")
                        .font(.system(size: 12, weight: .semibold, design: .rounded))
                        .foregroundStyle(Color(white: 0.65))
                }
            }

            if !context.state.isPaused {
                ProgressView(
                    timerInterval: context.state.intervalStartDate...context.state.intervalEndDate,
                    countsDown: true
                ) {
                    EmptyView()
                } currentValueLabel: {
                    EmptyView()
                }
                .tint(accent)
            }
        }
        .padding(16)
    }

    @ViewBuilder
    private func countdownText(state: WorkoutActivityAttributes.ContentState, fontSize: CGFloat) -> some View {
        if state.isPaused {
            Text(formatStaticTime(state.pausedRemainingSeconds))
                .font(.system(size: fontSize, weight: .bold, design: .rounded).monospacedDigit())
        } else {
            Text(timerInterval: state.intervalStartDate...state.intervalEndDate, countsDown: true)
                .font(.system(size: fontSize, weight: .bold, design: .rounded).monospacedDigit())
                .multilineTextAlignment(.trailing)
        }
    }

    private func formatStaticTime(_ seconds: Int) -> String {
        let clamped = max(0, seconds)
        return String(format: "%02d:%02d", clamped / 60, clamped % 60)
    }
}
