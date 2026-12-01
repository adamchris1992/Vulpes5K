import SwiftData
import SwiftUI

struct CheckInView: View {
    @Environment(\.modelContext) private var modelContext
    @Bindable var settings: UserSettings
    let workoutVM: WorkoutViewModel
    let strengthCompleted: Bool
    let healthKitManager: HealthKitManager
    let onDone: () -> Void

    @State private var rpe: Double = 5
    @State private var jointCheck: JointCheck = .none
    @State private var consoleDistanceText: String = ""
    @State private var repeatWeekChoice: Bool = false
    @State private var isSaving: Bool = false

    private var shouldSuggestRepeatWeek: Bool {
        rpe >= 8 && workoutVM.session.sessionNumber == 3
    }

    var body: some View {
        ZStack {
            SZTheme.background.ignoresSafeArea()

            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    VStack(alignment: .leading, spacing: 6) {
                        Text("SESSION COMPLETE")
                            .font(SZTheme.caption())
                            .foregroundStyle(SZTheme.mint)
                        Text("Post-Run Check-In")
                            .font(SZTheme.title(28))
                            .foregroundStyle(SZTheme.textPrimary)
                    }

                    // Summary Pill Row
                    HStack(spacing: 10) {
                        summaryStat(label: "DURATION", value: formattedDuration(Int(workoutVM.totalElapsedSeconds)))
                        summaryStat(label: "DISTANCE", value: settings.distanceUnit.format(meters: workoutVM.liveDistanceMeters))
                        summaryStat(label: "CALORIES", value: "\(Int(workoutVM.liveCaloriesBurned.rounded())) kcal")
                        summaryStat(label: "STRENGTH", value: strengthCompleted ? "Done" : "Skipped")
                    }

                    // Treadmill Calibration Prompt
                    if workoutVM.environment == .treadmill {
                        treadmillCalibrationCard
                    }

                    // RPE Slider
                    rpeCard

                    // Joint / Shin Check
                    jointCheckCard

                    // Adaptive Progression Rule
                    if shouldSuggestRepeatWeek {
                        repeatWeekCard
                    }

                    if jointCheck == .sharpPain {
                        sharpPainCard
                    }

                    Button {
                        saveAndFinish()
                    } label: {
                        Text(isSaving ? "Saving..." : "Save Workout")
                    }
                    .buttonStyle(SZPrimaryButtonStyle(accent: SZTheme.mint))
                    .disabled(isSaving)
                }
                .padding(.horizontal, SZTheme.outerPadding)
                .padding(.vertical, 20)
            }
        }
        .onAppear {
            if shouldSuggestRepeatWeek {
                repeatWeekChoice = true
            }
        }
    }

    private func summaryStat(label: String, value: String) -> some View {
        VStack(spacing: 4) {
            Text(label)
                .font(SZTheme.caption())
                .foregroundStyle(SZTheme.textSecondary)
            Text(value)
                .font(SZTheme.metricValue(18))
                .foregroundStyle(SZTheme.textPrimary)
        }
        .frame(maxWidth: .infinity)
        .szCard(padding: 12)
    }

    private var treadmillCalibrationCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("TREADMILL CALIBRATION")
                .font(SZTheme.caption())
                .foregroundStyle(SZTheme.iceBlue)
            Text("Enter your treadmill console's exact distance (\(settings.distanceUnit.label)) to refine future indoor accuracy.")
                .font(SZTheme.body())
                .foregroundStyle(SZTheme.textSecondary)

            HStack {
                Text("Console Distance")
                    .font(SZTheme.headline())
                    .foregroundStyle(SZTheme.textPrimary)
                Spacer()
                TextField("Optional", text: $consoleDistanceText)
                    .keyboardType(.decimalPad)
                    .multilineTextAlignment(.trailing)
                    .font(SZTheme.metricValue(20))
                    .foregroundStyle(SZTheme.textPrimary)
                    .frame(width: 100)
                Text(settings.distanceUnit.label)
                    .font(SZTheme.body())
                    .foregroundStyle(SZTheme.textSecondary)
            }
        }
        .szCard()
    }

    private var rpeCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("EFFORT (RPE)")
                    .font(SZTheme.caption())
                    .foregroundStyle(SZTheme.textSecondary)
                Spacer()
                Text("\(Int(rpe)) / 10")
                    .font(SZTheme.metricValue(20))
                    .foregroundStyle(rpe >= 8 ? SZTheme.amber : SZTheme.mint)
            }

            Slider(value: $rpe, in: 1...10, step: 1)
                .tint(rpe >= 8 ? SZTheme.amber : SZTheme.mint)

            HStack {
                Text("1 • Easy Talk Test")
                    .font(SZTheme.caption())
                    .foregroundStyle(SZTheme.textSecondary)
                Spacer()
                Text("10 • Max Effort")
                    .font(SZTheme.caption())
                    .foregroundStyle(SZTheme.textSecondary)
            }
        }
        .szCard()
    }

    private var jointCheckCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("JOINT & SHIN CHECK")
                .font(SZTheme.caption())
                .foregroundStyle(SZTheme.textSecondary)

            HStack(spacing: 8) {
                ForEach(JointCheck.allCases, id: \.self) { option in
                    Button {
                        jointCheck = option
                    } label: {
                        Text(option.rawValue)
                            .font(SZTheme.caption())
                            .foregroundStyle(jointCheck == option ? SZTheme.background : SZTheme.textPrimary)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 12)
                            .background(jointCheck == option ? option.color : SZTheme.surfaceElevated)
                            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        .szCard()
    }

    private var repeatWeekCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            Label("Repeat Week \(workoutVM.session.week) Recommended", systemImage: "arrow.counterclockwise.circle.fill")
                .font(SZTheme.headline())
                .foregroundStyle(SZTheme.amber)
            Text("Effort was high (RPE \(Int(rpe))) on Session 3. Repeating this week lets tendons and aerobic capacity catch up without pressure.")
                .font(SZTheme.body())
                .foregroundStyle(SZTheme.textSecondary)

            Toggle("Repeat Week \(workoutVM.session.week)", isOn: $repeatWeekChoice)
                .tint(SZTheme.amber)
                .font(SZTheme.headline())
                .foregroundStyle(SZTheme.textPrimary)
        }
        .szCard()
    }

    private var sharpPainCard: some View {
        HStack(spacing: 12) {
            Image(systemName: "bed.double.fill")
                .foregroundStyle(SZTheme.danger)
            VStack(alignment: .leading, spacing: 4) {
                Text("Take an Extra Rest Day")
                    .font(SZTheme.headline())
                    .foregroundStyle(SZTheme.textPrimary)
                Text("Sharp pain is a signal to pause. Rest at least 48 hours before your next session.")
                    .font(SZTheme.body())
                    .foregroundStyle(SZTheme.textSecondary)
            }
        }
        .szCard()
    }

    private func saveAndFinish() {
        isSaving = true

        var finalDistanceMeters = workoutVM.liveDistanceMeters
        if workoutVM.environment == .treadmill,
           let inputVal = Double(consoleDistanceText),
           inputVal > 0 {
            let consoleMeters = settings.distanceUnit.toMeters(inputVal)
            if let newFactor = workoutVM.locationManager.updatedCalibrationMultiplier(
                consoleDistanceMeters: consoleMeters,
                currentFactor: settings.strideCalibrationFactor
            ) {
                settings.strideCalibrationFactor = newFactor
            }
            finalDistanceMeters = consoleMeters
        }

        let calories = workoutVM.liveCaloriesBurned

        let sessionRecord = WorkoutSession(
            date: workoutVM.startDate,
            week: workoutVM.session.week,
            sessionNumber: workoutVM.session.sessionNumber,
            environment: workoutVM.environment,
            durationSeconds: Int(workoutVM.totalElapsedSeconds),
            distanceMeters: finalDistanceMeters,
            jogDurationSeconds: workoutVM.jogDurationSeconds,
            jogDistanceMeters: workoutVM.jogDistanceMeters,
            caloriesBurned: calories,
            rpe: Int(rpe),
            jointCheck: jointCheck,
            strengthCompleted: strengthCompleted
        )
        modelContext.insert(sessionRecord)

        settings.extraRestRecommended = (jointCheck == .sharpPain)
        settings.advanceSession(repeatCurrentWeek: shouldSuggestRepeatWeek && repeatWeekChoice)

        let endDate = workoutVM.endDate ?? Date()
        let routePoints = workoutVM.locationManager.routePoints
        let env = workoutVM.environment
        let healthEnabled = settings.healthKitEnabled

        Task {
            if healthEnabled {
                await healthKitManager.saveWorkout(
                    startDate: workoutVM.startDate,
                    endDate: endDate,
                    distanceMeters: finalDistanceMeters,
                    caloriesBurned: calories,
                    environment: env,
                    routePoints: routePoints
                )
            }
            isSaving = false
            onDone()
        }
    }

    private func formattedDuration(_ seconds: Int) -> String {
        let mins = seconds / 60
        let secs = seconds % 60
        return String(format: "%d:%02d", mins, secs)
    }
}
