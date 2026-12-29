import SwiftData
import SwiftUI

struct PlanAndSettingsView: View {
    @Query private var sessions: [WorkoutSession]
    @Bindable var settings: UserSettings
    let healthKitManager: HealthKitManager
    let onReopenOnboarding: () -> Void

    @State private var showResetProgramAlert = false

    private var completedDays: Set<Int> {
        Set(sessions.map(\.effectiveDay))
    }

    private var syllabus: [SessionTemplate] {
        TrainingCurriculum.generatePlan()
    }

    var body: some View {
        NavigationStack {
            ZStack {
                SZTheme.background.ignoresSafeArea()

                ScrollView {
                    VStack(alignment: .leading, spacing: 24) {
                        Text("Plan & Settings")
                            .font(SZTheme.title(28))
                            .foregroundStyle(SZTheme.textPrimary)

                        preferencesSection
                        paceAndBodySection
                        syllabusSection
                        resetProgramSection
                    }
                    .padding(.horizontal, SZTheme.outerPadding)
                    .padding(.vertical, 16)
                }
                .scrollDismissesKeyboard(.interactively)
            }
            .navigationBarHidden(true)
            .alert("Reset Program Progress?", isPresented: $showResetProgramAlert) {
                Button("Cancel", role: .cancel) {}
                Button("Reset Program", role: .destructive) {
                    settings.currentDay = 1
                    settings.extraRestRecommended = false
                }
            } message: {
                Text("This resets your current day back to Day 1 of the program. Your logged workout history and shoe mileage will not be deleted.")
            }
        }
    }

    private var preferencesSection: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("PREFERENCES")
                .font(SZTheme.caption())
                .foregroundStyle(SZTheme.textSecondary)

            VStack(spacing: 14) {
                HStack {
                    Text("5K Finish Style")
                        .font(SZTheme.headline())
                        .foregroundStyle(SZTheme.textPrimary)
                    Spacer()
                    Picker("Finish Style", selection: $settings.finishStyleRaw) {
                        ForEach(FinishStyle.allCases, id: \.rawValue) { style in
                            Text(style == .continuous ? "Continuous" : "Galloway 9:1").tag(style.rawValue)
                        }
                    }
                    .tint(SZTheme.mint)
                }

                Divider().overlay(SZTheme.border)

                HStack {
                    Text("Distance Units")
                        .font(SZTheme.headline())
                        .foregroundStyle(SZTheme.textPrimary)
                    Spacer()
                    Picker("Units", selection: $settings.distanceUnitRaw) {
                        ForEach(DistanceUnit.allCases, id: \.rawValue) { unit in
                            Text(unit.label.uppercased()).tag(unit.rawValue)
                        }
                    }
                    .pickerStyle(.segmented)
                    .frame(width: 120)
                }

                Divider().overlay(SZTheme.border)

                HStack {
                    Text("Speed & Body Units")
                        .font(SZTheme.headline())
                        .foregroundStyle(SZTheme.textPrimary)
                    Spacer()
                    Picker("Profile Units", selection: $settings.profileUnitRaw) {
                        ForEach(DistanceUnit.allCases, id: \.rawValue) { unit in
                            Text(unit == .km ? "KPH / KG" : "MPH / LBS").tag(unit.rawValue)
                        }
                    }
                    .pickerStyle(.segmented)
                    .frame(width: 170)
                }

                Divider().overlay(SZTheme.border)

                Toggle("Voice Cues", isOn: $settings.voiceCuesEnabled)
                    .tint(SZTheme.mint)
                    .font(SZTheme.headline())
                    .foregroundStyle(SZTheme.textPrimary)

                Toggle("Haptic Alerts", isOn: $settings.hapticsEnabled)
                    .tint(SZTheme.mint)
                    .font(SZTheme.headline())
                    .foregroundStyle(SZTheme.textPrimary)

                if healthKitManager.isAvailable {
                    Toggle("Apple Health Sync", isOn: Binding(
                        get: { settings.healthKitEnabled },
                        set: { newValue in
                            if newValue {
                                Task {
                                    settings.healthKitEnabled = await healthKitManager.requestAuthorization()
                                }
                            } else {
                                settings.healthKitEnabled = false
                            }
                        }
                    ))
                    .tint(SZTheme.mint)
                    .font(SZTheme.headline())
                    .foregroundStyle(SZTheme.textPrimary)
                }

                Divider().overlay(SZTheme.border)

                VStack(alignment: .leading, spacing: 6) {
                    HStack {
                        Text("Shoe Mileage Threshold")
                            .font(SZTheme.headline())
                            .foregroundStyle(SZTheme.textPrimary)
                        Spacer()
                        Text(settings.distanceUnit.format(meters: settings.shoeMileageThresholdMeters))
                            .font(SZTheme.metricValue(16))
                            .foregroundStyle(SZTheme.amber)
                    }
                    Slider(
                        value: $settings.shoeMileageThresholdMeters,
                        in: 300_000...800_000,
                        step: 25_000
                    )
                    .tint(SZTheme.amber)
                }

                Divider().overlay(SZTheme.border)

                Button("Re-run Onboarding") {
                    onReopenOnboarding()
                }
                .font(SZTheme.headline())
                .foregroundStyle(SZTheme.iceBlue)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .szCard()
        }
    }

    private var paceAndBodySection: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("PACES & BODY PROFILE")
                .font(SZTheme.caption())
                .foregroundStyle(SZTheme.textSecondary)

            PaceAndBodyFieldsView(settings: settings)
                .szCard()
        }
    }

    private var syllabusSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("72-DAY SCHEDULE")
                .font(SZTheme.caption())
                .foregroundStyle(SZTheme.textSecondary)

            ForEach(syllabus) { dayPlan in
                let isCurrent = settings.currentDay == dayPlan.day
                let isDone = completedDays.contains(dayPlan.day)
                Button {
                    settings.currentDay = dayPlan.day
                } label: {
                    HStack(spacing: 12) {
                        VStack(alignment: .leading, spacing: 3) {
                            Text("DAY \(dayPlan.day) • \(dayPlan.phase.rawValue.uppercased())")
                                .font(SZTheme.caption())
                                .foregroundStyle(isCurrent ? SZTheme.mint : SZTheme.textSecondary)
                            Text(dayPlan.summary)
                                .font(SZTheme.headline())
                                .foregroundStyle(SZTheme.textPrimary)
                            if dayPlan.isInclinePhase {
                                Text("5.0 km • 5.0 mph continuous • no walking")
                                    .font(SZTheme.caption())
                                    .foregroundStyle(SZTheme.amber)
                            } else {
                                Text("\(formatMinutesSeconds(dayPlan.activeDurationSeconds)) active • Est. \(settings.distanceUnit.format(meters: dayPlan.estimatedDistanceKm * 1000))")
                                    .font(SZTheme.caption())
                                    .foregroundStyle(SZTheme.textSecondary)
                            }
                        }
                        Spacer()
                        if isDone {
                            Image(systemName: "checkmark.circle.fill")
                                .foregroundStyle(SZTheme.mint)
                        } else if isCurrent {
                            Text("CURRENT")
                                .font(SZTheme.caption())
                                .foregroundStyle(SZTheme.background)
                                .padding(.horizontal, 8)
                                .padding(.vertical, 4)
                                .background(SZTheme.mint)
                                .clipShape(Capsule())
                        }
                    }
                    .szCard(padding: 14)
                    .overlay(
                        RoundedRectangle(cornerRadius: SZTheme.cardRadius, style: .continuous)
                            .strokeBorder(isCurrent ? SZTheme.mint.opacity(0.6) : Color.clear, lineWidth: 1.5)
                    )
                }
                .buttonStyle(.plain)
            }
        }
    }

    private func formatMinutesSeconds(_ seconds: Int) -> String {
        let mins = seconds / 60
        let secs = seconds % 60
        return String(format: "%d:%02d", mins, secs)
    }

    private var resetProgramSection: some View {
        Button {
            showResetProgramAlert = true
        } label: {
            Text("Reset Program Progress")
                .font(SZTheme.headline())
                .foregroundStyle(SZTheme.danger)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 14)
                .background(SZTheme.surface)
                .clipShape(RoundedRectangle(cornerRadius: SZTheme.buttonRadius, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: SZTheme.buttonRadius, style: .continuous)
                        .strokeBorder(SZTheme.danger.opacity(0.4), lineWidth: 1)
                )
        }
        .buttonStyle(.plain)
    }
}

#Preview {
    PlanAndSettingsView(
        settings: UserSettings(hasCompletedOnboarding: true, currentDay: 6),
        healthKitManager: HealthKitManager(),
        onReopenOnboarding: {}
    )
    .modelContainer(PreviewSampleData.container)
}
