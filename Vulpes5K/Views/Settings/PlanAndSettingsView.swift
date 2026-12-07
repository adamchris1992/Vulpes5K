import SwiftData
import SwiftUI

struct PlanAndSettingsView: View {
    @Query private var sessions: [WorkoutSession]
    @Bindable var settings: UserSettings
    let healthKitManager: HealthKitManager
    let onReopenOnboarding: () -> Void

    @State private var expandedWeek: Int?
    @State private var showResetProgramAlert = false

    private var completedSessionKeys: Set<String> {
        Set(sessions.map { "\($0.week)-\($0.sessionNumber)" })
    }

    private var syllabus: [WeekPlan] {
        TrainingCurriculum.generatePlan(
            includeWeekZero: true,
            finishStyle: settings.finishStyle
        )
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
                    settings.currentWeek = (settings.baseline == .completeBeginner) ? 0 : 1
                    settings.currentSession = 1
                    settings.extraRestRecommended = false
                }
            } message: {
                Text("This resets your current week and session back to the start of the program. Your logged workout history and shoe mileage will not be deleted.")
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
            Text("20-WEEK SYLLABUS")
                .font(SZTheme.caption())
                .foregroundStyle(SZTheme.textSecondary)

            ForEach(syllabus) { weekPlan in
                let weekCompletedCount = (1...3).filter { completedSessionKeys.contains("\(weekPlan.week)-\($0)") }.count
                let isWeekCompleted = weekCompletedCount == 3
                VStack(alignment: .leading, spacing: 10) {
                    Button {
                        withAnimation(.easeInOut(duration: 0.2)) {
                            expandedWeek = (expandedWeek == weekPlan.week) ? nil : weekPlan.week
                        }
                    } label: {
                        HStack {
                            VStack(alignment: .leading, spacing: 3) {
                                Text(weekPlan.week == 0 ? "WEEK 0 • PREP" : "WEEK \(weekPlan.week) • \(weekPlan.phase.rawValue.uppercased())")
                                    .font(SZTheme.caption())
                                    .foregroundStyle(weekPlan.week == settings.currentWeek ? SZTheme.mint : SZTheme.textSecondary)
                                Text(weekPlan.summary)
                                    .font(SZTheme.headline())
                                    .foregroundStyle(SZTheme.textPrimary)
                            }
                            Spacer()
                            if isWeekCompleted {
                                Image(systemName: "checkmark.circle.fill")
                                    .foregroundStyle(SZTheme.mint)
                            } else if weekCompletedCount > 0 {
                                Text("\(weekCompletedCount)/3")
                                    .font(SZTheme.caption())
                                    .foregroundStyle(SZTheme.mint)
                            }
                            Image(systemName: expandedWeek == weekPlan.week ? "chevron.up" : "chevron.down")
                                .foregroundStyle(SZTheme.textSecondary)
                        }
                    }
                    .buttonStyle(.plain)

                    if expandedWeek == weekPlan.week {
                        Divider().overlay(SZTheme.border)

                        HStack(spacing: 8) {
                            ForEach(weekPlan.sessions) { session in
                                let isCurrent = (settings.currentWeek == weekPlan.week && settings.currentSession == session.sessionNumber)
                                let isDone = completedSessionKeys.contains("\(weekPlan.week)-\(session.sessionNumber)")
                                Button {
                                    settings.currentWeek = weekPlan.week
                                    settings.currentSession = session.sessionNumber
                                } label: {
                                    HStack(spacing: 4) {
                                        if isDone {
                                            Image(systemName: "checkmark.circle.fill")
                                                .font(.caption2)
                                        }
                                        Text("Session \(session.sessionNumber)")
                                    }
                                    .font(SZTheme.caption())
                                    .foregroundStyle(isCurrent ? SZTheme.background : (isDone ? SZTheme.mint : SZTheme.textPrimary))
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 10)
                                    .background(isCurrent ? SZTheme.mint : SZTheme.surfaceElevated)
                                    .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }
                }
                .szCard(padding: 14)
            }
        }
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
        settings: UserSettings(hasCompletedOnboarding: true, currentWeek: 4, currentSession: 2),
        healthKitManager: HealthKitManager(),
        onReopenOnboarding: {}
    )
    .modelContainer(PreviewSampleData.container)
}
