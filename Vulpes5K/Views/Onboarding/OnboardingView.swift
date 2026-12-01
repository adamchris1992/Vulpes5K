import SwiftData
import SwiftUI

struct OnboardingView: View {
    @Bindable var settings: UserSettings
    var healthKitManager: HealthKitManager
    var onFinish: () -> Void

    @State private var step: Int = 0
    @State private var ageText: String = ""

    var body: some View {
        ZStack {
            SZTheme.background.ignoresSafeArea()

            VStack(spacing: 24) {
                // Step indicator
                HStack(spacing: 8) {
                    ForEach(0..<5, id: \.self) { index in
                        Capsule()
                            .fill(index <= step ? SZTheme.mint : SZTheme.border)
                            .frame(height: 4)
                    }
                }
                .padding(.top, 12)

                ScrollView {
                    VStack(alignment: .leading, spacing: 20) {
                        switch step {
                        case 0: baselineStep
                        case 1: environmentStep
                        case 2: finishStyleStep
                        case 3: pacesAndBodyStep
                        default: zone2Step
                        }
                    }
                    .padding(.top, 8)
                }

                HStack(spacing: 12) {
                    if step > 0 {
                        Button("Back") {
                            withAnimation(.easeInOut(duration: 0.2)) {
                                step -= 1
                            }
                        }
                        .buttonStyle(SZSecondaryButtonStyle())
                    }

                    Button(step < 4 ? "Continue" : "Start Training") {
                        if step < 4 {
                            withAnimation(.easeInOut(duration: 0.2)) {
                                step += 1
                            }
                        } else {
                            completeOnboarding()
                        }
                    }
                    .buttonStyle(SZPrimaryButtonStyle(accent: SZTheme.mint))
                }
                .padding(.bottom, 12)
            }
            .padding(.horizontal, SZTheme.outerPadding)
        }
        .onAppear {
            if let age = settings.userAge {
                ageText = String(age)
            }
        }
    }

    private var baselineStep: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("STARTING BASELINE")
                .font(SZTheme.caption())
                .foregroundStyle(SZTheme.mint)
            Text("Where are you starting from?")
                .font(SZTheme.title(26))
                .foregroundStyle(SZTheme.textPrimary)
            Text("Tendons and joints adapt slower than your lungs. Choose the entry point that matches your current routine.")
                .font(SZTheme.body())
                .foregroundStyle(SZTheme.textSecondary)

            ForEach(BaselineLevel.allCases, id: \.self) { level in
                optionCard(
                    title: level.title,
                    subtitle: level.subtitle,
                    isSelected: settings.baseline == level
                ) {
                    settings.baseline = level
                    settings.currentWeek = (level == .completeBeginner) ? 0 : 1
                    settings.currentSession = 1
                }
            }
        }
    }

    private var environmentStep: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("PRIMARY ENVIRONMENT")
                .font(SZTheme.caption())
                .foregroundStyle(SZTheme.iceBlue)
            Text("Where will you run most often?")
                .font(SZTheme.title(26))
                .foregroundStyle(SZTheme.textPrimary)
            Text("You can switch between Outdoor GPS and Treadmill pedometer tracking before any session.")
                .font(SZTheme.body())
                .foregroundStyle(SZTheme.textSecondary)

            ForEach(WorkoutEnvironment.allCases, id: \.self) { env in
                optionCard(
                    title: env.title,
                    subtitle: env == .outdoor
                        ? "Uses GPS for live distance, pace, and Apple Health route mapping."
                        : "Uses motion cadence & calibrated stride length—no GPS required.",
                    icon: env.icon,
                    isSelected: settings.preferredEnvironment == env
                ) {
                    settings.preferredEnvironment = env
                }
            }
        }
    }

    private var finishStyleStep: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("5K FINISH STYLE")
                .font(SZTheme.caption())
                .foregroundStyle(SZTheme.amber)
            Text("How do you want to finish 5.0 km?")
                .font(SZTheme.title(26))
                .foregroundStyle(SZTheme.textPrimary)
            Text("Both paths build safely to 5.0 km over 12 weeks. You can change this later in Settings.")
                .font(SZTheme.body())
                .foregroundStyle(SZTheme.textSecondary)

            ForEach(FinishStyle.allCases, id: \.self) { style in
                optionCard(
                    title: style.title,
                    subtitle: style.subtitle,
                    isSelected: settings.finishStyle == style
                ) {
                    settings.finishStyle = style
                }
            }
        }
    }

    private var pacesAndBodyStep: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("PACES & BODY PROFILE")
                .font(SZTheme.caption())
                .foregroundStyle(SZTheme.iceBlue)
            Text("Dial in your speeds & stats")
                .font(SZTheme.title(26))
                .foregroundStyle(SZTheme.textPrimary)
            Text("Optional: enter your usual walk/jog speeds for exact treadmill distance, plus height and weight for live calorie tracking.")
                .font(SZTheme.body())
                .foregroundStyle(SZTheme.textSecondary)

            VStack(alignment: .leading, spacing: 14) {
                HStack {
                    Text("Units")
                        .font(SZTheme.headline())
                        .foregroundStyle(SZTheme.textPrimary)
                    Spacer()
                    Picker("Units", selection: $settings.distanceUnitRaw) {
                        ForEach(DistanceUnit.allCases, id: \.rawValue) { unit in
                            Text(unit == .km ? "KM / KG" : "MI / LBS").tag(unit.rawValue)
                        }
                    }
                    .pickerStyle(.segmented)
                    .frame(width: 170)
                }

                Divider().overlay(SZTheme.border)

                PaceAndBodyFieldsView(settings: settings)
            }
            .szCard()
        }
    }

    private var zone2Step: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("ZONE 2 GUARDRAIL")
                .font(SZTheme.caption())
                .foregroundStyle(SZTheme.violet)
            Text("Keep your easy pace truly easy")
                .font(SZTheme.title(26))
                .foregroundStyle(SZTheme.textPrimary)
            Text("Optional: enter your age (or read from Apple Health) to estimate your Zone 2 ceiling (~70–75% Max HR). We'll also play calm Talk Test reminders during longer jogs.")
                .font(SZTheme.body())
                .foregroundStyle(SZTheme.textSecondary)

            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    Text("Age (Optional)")
                        .font(SZTheme.headline())
                        .foregroundStyle(SZTheme.textPrimary)
                    Spacer()
                    TextField("e.g. 32", text: $ageText)
                        .keyboardType(.numberPad)
                        .multilineTextAlignment(.trailing)
                        .font(SZTheme.metricValue(20))
                        .foregroundStyle(SZTheme.textPrimary)
                        .frame(width: 80)
                        .onChange(of: ageText) { _, newValue in
                            settings.userAge = Int(newValue)
                        }
                }

                if let ceiling = TrainingCurriculum.zone2CeilingBPM(age: Int(ageText)),
                   let floor = TrainingCurriculum.zone2FloorBPM(age: Int(ageText)) {
                    HStack {
                        Image(systemName: "heart.fill")
                            .foregroundStyle(SZTheme.mint)
                        Text("Target Zone 2: \(floor)–\(ceiling) BPM")
                            .font(SZTheme.headline())
                            .foregroundStyle(SZTheme.mint)
                    }
                    .padding(.top, 4)
                }

                if healthKitManager.isAvailable {
                    Button {
                        Task {
                            let granted = await healthKitManager.requestAuthorization()
                            settings.healthKitEnabled = granted
                            if granted, let age = healthKitManager.fetchUserAge() {
                                ageText = String(age)
                                settings.userAge = age
                            }
                        }
                    } label: {
                        Label("Connect Apple Health", systemImage: "heart.text.square")
                    }
                    .buttonStyle(SZSecondaryButtonStyle(tint: SZTheme.iceBlue))
                    .padding(.top, 4)
                }
            }
            .szCard()
        }
    }

    private func optionCard(
        title: String,
        subtitle: String,
        icon: String? = nil,
        isSelected: Bool,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            HStack(alignment: .top, spacing: 14) {
                if let icon {
                    Image(systemName: icon)
                        .font(.title2)
                        .foregroundStyle(isSelected ? SZTheme.mint : SZTheme.textSecondary)
                        .frame(width: 32)
                }
                VStack(alignment: .leading, spacing: 6) {
                    Text(title)
                        .font(SZTheme.headline())
                        .foregroundStyle(SZTheme.textPrimary)
                        .multilineTextAlignment(.leading)
                    Text(subtitle)
                        .font(SZTheme.body())
                        .foregroundStyle(SZTheme.textSecondary)
                        .multilineTextAlignment(.leading)
                }
                Spacer()
                Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                    .font(.title3)
                    .foregroundStyle(isSelected ? SZTheme.mint : SZTheme.textSecondary)
            }
            .padding(SZTheme.cardPadding)
            .background(isSelected ? SZTheme.surfaceElevated : SZTheme.surface)
            .clipShape(RoundedRectangle(cornerRadius: SZTheme.cardRadius, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: SZTheme.cardRadius, style: .continuous)
                    .strokeBorder(isSelected ? SZTheme.mint : SZTheme.border, lineWidth: isSelected ? 1.5 : 1)
            )
        }
        .buttonStyle(.plain)
    }

    private func completeOnboarding() {
        settings.hasCompletedOnboarding = true
        onFinish()
    }
}

#Preview {
    OnboardingView(
        settings: UserSettings(),
        healthKitManager: HealthKitManager(),
        onFinish: {}
    )
}
