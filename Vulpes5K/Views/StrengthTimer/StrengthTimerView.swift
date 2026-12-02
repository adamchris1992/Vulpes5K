import SwiftUI
import UIKit

struct StrengthTimerView: View {
    @Bindable var viewModel: StrengthViewModel
    let onSkip: () -> Void

    var body: some View {
        ZStack {
            SZTheme.background.ignoresSafeArea()

            VStack(spacing: 24) {
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("POST-RUN STRENGTH")
                            .font(SZTheme.caption())
                            .foregroundStyle(SZTheme.violet)
                        Text("Round \(viewModel.currentRound) of \(viewModel.totalRounds)")
                            .font(SZTheme.headline())
                            .foregroundStyle(SZTheme.textPrimary)
                    }
                    Spacer()
                    Button("Skip / Mark Done Later") {
                        viewModel.cancel()
                        onSkip()
                    }
                    .font(SZTheme.caption())
                    .foregroundStyle(SZTheme.textSecondary)
                }

                Spacer(minLength: 8)

                // Posture symbol + circular progress
                ZStack {
                    Circle()
                        .stroke(SZTheme.surfaceElevated, lineWidth: 16)

                    Circle()
                        .trim(from: 0, to: 1.0 - viewModel.progress)
                        .stroke(SZTheme.violet, style: StrokeStyle(lineWidth: 16, lineCap: .round))
                        .rotationEffect(.degrees(-90))
                        .animation(.linear(duration: 0.05), value: viewModel.progress)

                    VStack(spacing: 10) {
                        Image(systemName: viewModel.currentExercise.symbolName)
                            .font(.system(size: 44))
                            .foregroundStyle(SZTheme.violet)

                        Text(formatTime(viewModel.remainingSeconds))
                            .font(SZTheme.heroTimer(54))
                            .foregroundStyle(SZTheme.textPrimary)
                    }
                }
                .frame(width: 240, height: 240)

                VStack(spacing: 8) {
                    Text(viewModel.currentExercise.name)
                        .font(SZTheme.title(24))
                        .foregroundStyle(SZTheme.textPrimary)
                        .multilineTextAlignment(.center)

                    Text(viewModel.currentExercise.instruction)
                        .font(SZTheme.body())
                        .foregroundStyle(SZTheme.textSecondary)
                        .multilineTextAlignment(.center)
                }
                .szCard()

                Spacer(minLength: 8)

                HStack(spacing: 12) {
                    Button {
                        viewModel.togglePause()
                    } label: {
                        Label(viewModel.isRunning ? "Pause" : "Resume", systemImage: viewModel.isRunning ? "pause.fill" : "play.fill")
                    }
                    .buttonStyle(SZPrimaryButtonStyle(accent: SZTheme.violet))

                    Button {
                        viewModel.skipExercise()
                    } label: {
                        Label("Next", systemImage: "forward.fill")
                    }
                    .buttonStyle(SZSecondaryButtonStyle())
                }
            }
            .padding(.horizontal, SZTheme.outerPadding)
            .padding(.vertical, 16)
        }
        .onAppear {
            UIApplication.shared.isIdleTimerDisabled = true
            if !viewModel.isRunning && !viewModel.isCompleted {
                viewModel.start()
            }
        }
        .onDisappear {
            UIApplication.shared.isIdleTimerDisabled = false
        }
    }

    private func formatTime(_ seconds: TimeInterval) -> String {
        let total = max(0, Int(ceil(seconds)))
        return String(format: "00:%02d", total)
    }
}

#Preview {
    StrengthTimerView(
        viewModel: StrengthViewModel(audioManager: AudioCueManager()),
        onSkip: {}
    )
}
