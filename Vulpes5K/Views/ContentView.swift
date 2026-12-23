import SwiftData
import SwiftUI

enum ActiveSessionFlow: Identifiable {
    case workout(WorkoutViewModel)

    var id: String {
        switch self {
        case .workout: return "workout"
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

    var body: some View {
        Group {
            if let settings = settingsList.first {
                mainContent(settings: settings)
            } else {
                ZStack {
                    SZTheme.background.ignoresSafeArea()
                    ProgressView()
                        .tint(SZTheme.mint)
                }
                .task {
                    if settingsList.isEmpty {
                        modelContext.insert(UserSettings())
                    }
                }
            }
        }
    }

    @ViewBuilder
    private func mainContent(settings: UserSettings) -> some View {
        TabView {
            TrainView(settings: settings) { template, environment in
                startWorkout(template: template, environment: environment, settings: settings)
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
                    distanceUnit: settings.distanceUnit
                )
            }
        }
    }

    private func startWorkout(template: SessionTemplate, environment: WorkoutEnvironment, settings: UserSettings) {
        audioManager.voiceCuesEnabled = settings.voiceCuesEnabled
        audioManager.hapticsEnabled = settings.hapticsEnabled

        let workoutVM = WorkoutViewModel(
            session: template,
            environment: .treadmill,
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
            if !workoutVM.endedEarly {
                saveCompletedWorkout(workoutVM, settings: settings)
            }
            activeFlow = nil
        }

        workoutVM.start(strideCalibrationFactor: settings.strideCalibrationFactor)
        activeFlow = .workout(workoutVM)
    }

    private func saveCompletedWorkout(_ workoutVM: WorkoutViewModel, settings: UserSettings) {
        let finalDistanceMeters = workoutVM.liveDistanceMeters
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
            rpe: 5,
            jointCheck: .none,
            strengthCompleted: false
        )
        modelContext.insert(sessionRecord)

        settings.extraRestRecommended = false
        settings.advanceSession(repeatCurrentWeek: false)

        let endDate = workoutVM.endDate ?? Date()
        let routePoints = workoutVM.locationManager.routePoints
        let env = workoutVM.environment
        let healthEnabled = settings.healthKitEnabled

        if healthEnabled {
            Task {
                await healthKitManager.saveWorkout(
                    startDate: workoutVM.startDate,
                    endDate: endDate,
                    distanceMeters: finalDistanceMeters,
                    caloriesBurned: calories,
                    environment: env,
                    routePoints: routePoints
                )
            }
        }
    }
}

#Preview {
    ContentView()
        .modelContainer(PreviewSampleData.container)
}
