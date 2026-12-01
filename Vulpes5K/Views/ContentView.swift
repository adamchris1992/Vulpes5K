import SwiftData
import SwiftUI

enum ActiveSessionFlow: Identifiable {
    case workout(WorkoutViewModel)
    case strength(WorkoutViewModel, StrengthViewModel)
    case checkIn(WorkoutViewModel, Bool)

    var id: String {
        switch self {
        case .workout: return "workout"
        case .strength: return "strength"
        case .checkIn: return "checkIn"
        }
    }
}

struct ContentView: View {
    @Environment(\.modelContext) private var modelContext
    @Query private var settingsList: [UserSettings]

    @State private var audioManager = AudioCueManager()
    @State private var locationManager = LocationPedometerManager()
    @State private var healthKitManager = HealthKitManager()

    @State private var activeFlow: ActiveSessionFlow?
    @State private var showOnboarding: Bool = false

    private var settings: UserSettings {
        if let existing = settingsList.first {
            return existing
        }
        let created = UserSettings()
        modelContext.insert(created)
        return created
    }

    var body: some View {
        TabView {
            TrainView(settings: settings) { template, environment in
                startWorkout(template: template, environment: environment)
            }
            .tabItem {
                Label("Train", systemImage: "figure.run")
            }

            StrideProgressView(settings: settings)
                .tabItem {
                    Label("Progress", systemImage: "chart.line.uptrend.xyaxis")
                }

            PlanAndSettingsView(
                settings: settings,
                healthKitManager: healthKitManager,
                onReopenOnboarding: {
                    showOnboarding = true
                }
            )
            .tabItem {
                Label("Plan", systemImage: "slider.horizontal.3")
            }
        }
        .tint(SZTheme.mint)
        .preferredColorScheme(.dark)
        .onAppear {
            if !settings.hasCompletedOnboarding {
                showOnboarding = true
            }
        }
        .fullScreenCover(isPresented: $showOnboarding) {
            OnboardingView(settings: settings, healthKitManager: healthKitManager) {
                showOnboarding = false
            }
        }
        .fullScreenCover(item: $activeFlow) { flow in
            switch flow {
            case .workout(let workoutVM):
                WorkoutPlayerView(
                    viewModel: workoutVM,
                    distanceUnit: settings.distanceUnit,
                    zone2CeilingBPM: TrainingCurriculum.zone2CeilingBPM(age: settings.userAge)
                )
            case .strength(let workoutVM, let strengthVM):
                StrengthTimerView(viewModel: strengthVM) {
                    activeFlow = .checkIn(workoutVM, false)
                }
            case .checkIn(let workoutVM, let strengthDone):
                CheckInView(
                    settings: settings,
                    workoutVM: workoutVM,
                    strengthCompleted: strengthDone,
                    healthKitManager: healthKitManager
                ) {
                    activeFlow = nil
                }
            }
        }
    }

    private func startWorkout(template: SessionTemplate, environment: WorkoutEnvironment) {
        audioManager.voiceCuesEnabled = settings.voiceCuesEnabled
        audioManager.hapticsEnabled = settings.hapticsEnabled

        let workoutVM = WorkoutViewModel(
            session: template,
            environment: environment,
            finishStyle: settings.finishStyle,
            walkSpeedKph: settings.walkSpeedKph,
            jogSpeedKph: settings.jogSpeedKph,
            weightKg: settings.weightKg,
            heightCm: settings.heightCm,
            userAge: settings.userAge,
            audioManager: audioManager,
            locationManager: locationManager
        )
        workoutVM.onWorkoutCompleted = {
            let strengthVM = StrengthViewModel(audioManager: audioManager)
            strengthVM.onCompleted = {
                activeFlow = .checkIn(workoutVM, true)
            }
            activeFlow = .strength(workoutVM, strengthVM)
        }

        workoutVM.start(strideCalibrationFactor: settings.strideCalibrationFactor)
        activeFlow = .workout(workoutVM)
    }
}

#Preview {
    ContentView()
        .modelContainer(PreviewSampleData.container)
}
