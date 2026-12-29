import Foundation
import SwiftData

@Model
final class UserSettings {
    var hasCompletedOnboarding: Bool
    var baselineRaw: String
    var preferredEnvironmentRaw: String
    var finishStyleRaw: String
    var distanceUnitRaw: String
    var profileUnitRaw: String = DistanceUnit.mi.rawValue
    var userAge: Int?
    var walkSpeedKph: Double?
    var jogSpeedKph: Double?
    var weightKg: Double?
    var heightCm: Double?
    var biologicalSexRaw: String? = nil
    var currentWeek: Int
    var currentSession: Int
    var currentDay: Int = 1
    var voiceCuesEnabled: Bool
    var hapticsEnabled: Bool
    var healthKitEnabled: Bool
    var strideCalibrationFactor: Double
    var shoeMileageThresholdMeters: Double
    var shoeMileageResetDate: Date? = nil
    var extraRestRecommended: Bool

    init(
        hasCompletedOnboarding: Bool = false,
        baseline: BaselineLevel = .activeWalker,
        preferredEnvironment: WorkoutEnvironment = .treadmill,
        finishStyle: FinishStyle = .continuous,
        distanceUnit: DistanceUnit = .mi,
        profileUnit: DistanceUnit = .mi,
        userAge: Int? = nil,
        walkSpeedKph: Double? = nil,
        jogSpeedKph: Double? = nil,
        weightKg: Double? = nil,
        heightCm: Double? = nil,
        biologicalSex: BiologicalSex? = nil,
        currentWeek: Int = 1,
        currentSession: Int = 1,
        currentDay: Int = 1,
        voiceCuesEnabled: Bool = true,
        hapticsEnabled: Bool = true,
        healthKitEnabled: Bool = false,
        strideCalibrationFactor: Double = 1.0,
        shoeMileageThresholdMeters: Double = 500_000,
        shoeMileageResetDate: Date? = nil,
        extraRestRecommended: Bool = false
    ) {
        self.hasCompletedOnboarding = hasCompletedOnboarding
        self.baselineRaw = baseline.rawValue
        self.preferredEnvironmentRaw = preferredEnvironment.rawValue
        self.finishStyleRaw = finishStyle.rawValue
        self.distanceUnitRaw = distanceUnit.rawValue
        self.profileUnitRaw = profileUnit.rawValue
        self.userAge = userAge
        self.walkSpeedKph = walkSpeedKph
        self.jogSpeedKph = jogSpeedKph
        self.weightKg = weightKg
        self.heightCm = heightCm
        self.biologicalSexRaw = biologicalSex?.rawValue
        self.currentWeek = currentWeek
        self.currentSession = currentSession
        self.currentDay = currentDay
        self.voiceCuesEnabled = voiceCuesEnabled
        self.hapticsEnabled = hapticsEnabled
        self.healthKitEnabled = healthKitEnabled
        self.strideCalibrationFactor = strideCalibrationFactor
        self.shoeMileageThresholdMeters = shoeMileageThresholdMeters
        self.shoeMileageResetDate = shoeMileageResetDate
        self.extraRestRecommended = extraRestRecommended
    }

    var baseline: BaselineLevel {
        get { BaselineLevel(rawValue: baselineRaw) ?? .activeWalker }
        set { baselineRaw = newValue.rawValue }
    }

    var preferredEnvironment: WorkoutEnvironment {
        get { WorkoutEnvironment(rawValue: preferredEnvironmentRaw) ?? .outdoor }
        set { preferredEnvironmentRaw = newValue.rawValue }
    }

    var finishStyle: FinishStyle {
        get { FinishStyle(rawValue: finishStyleRaw) ?? .continuous }
        set { finishStyleRaw = newValue.rawValue }
    }

    var distanceUnit: DistanceUnit {
        get { DistanceUnit(rawValue: distanceUnitRaw) ?? .mi }
        set { distanceUnitRaw = newValue.rawValue }
    }

    var profileUnit: DistanceUnit {
        get { DistanceUnit(rawValue: profileUnitRaw) ?? .mi }
        set { profileUnitRaw = newValue.rawValue }
    }

    var biologicalSex: BiologicalSex? {
        get { biologicalSexRaw.flatMap(BiologicalSex.init(rawValue:)) }
        set { biologicalSexRaw = newValue?.rawValue }
    }

    func advanceDay(repeatCurrentDay: Bool = false) {
        if repeatCurrentDay {
            return
        }
        if currentDay < TrainingCurriculum.totalDays {
            currentDay += 1
        }
    }

    func advanceSession(repeatCurrentWeek: Bool) {
        advanceDay(repeatCurrentDay: repeatCurrentWeek)
    }
}

@Model
final class WorkoutSession {
    var id: UUID
    var date: Date
    var week: Int
    var sessionNumber: Int
    var day: Int = 0
    var environmentRaw: String
    var durationSeconds: Int
    var distanceMeters: Double
    var jogDurationSeconds: Int
    var jogDistanceMeters: Double
    var caloriesBurned: Double = 0
    var rpe: Int
    var jointCheckRaw: String
    var strengthCompleted: Bool
    var notes: String

    init(
        id: UUID = UUID(),
        date: Date = .now,
        week: Int = 0,
        sessionNumber: Int = 0,
        day: Int = 0,
        environment: WorkoutEnvironment,
        durationSeconds: Int,
        distanceMeters: Double,
        jogDurationSeconds: Int = 0,
        jogDistanceMeters: Double = 0,
        caloriesBurned: Double = 0,
        rpe: Int = 5,
        jointCheck: JointCheck = .none,
        strengthCompleted: Bool = false,
        notes: String = ""
    ) {
        self.id = id
        self.date = date
        self.week = week
        self.sessionNumber = sessionNumber
        self.day = day
        self.environmentRaw = environment.rawValue
        self.durationSeconds = durationSeconds
        self.distanceMeters = distanceMeters
        self.jogDurationSeconds = jogDurationSeconds
        self.jogDistanceMeters = jogDistanceMeters
        self.caloriesBurned = caloriesBurned
        self.rpe = rpe
        self.jointCheckRaw = jointCheck.rawValue
        self.strengthCompleted = strengthCompleted
        self.notes = notes
    }

    var effectiveDay: Int {
        if day > 0 { return day }
        return max(1, (max(1, week) - 1) * 3 + max(1, sessionNumber))
    }

    var environment: WorkoutEnvironment {
        WorkoutEnvironment(rawValue: environmentRaw) ?? .outdoor
    }

    var jointCheck: JointCheck {
        JointCheck(rawValue: jointCheckRaw) ?? .none
    }

    var averagePaceSecondsPerKm: Double? {
        guard distanceMeters >= 100, durationSeconds > 0 else { return nil }
        return Double(durationSeconds) / (distanceMeters / 1000.0)
    }
}

enum PreviewSampleData {
    @MainActor
    static var container: ModelContainer {
        let config = ModelConfiguration(isStoredInMemoryOnly: true)
        let container = try! ModelContainer(for: UserSettings.self, WorkoutSession.self, configurations: config)
        let settings = UserSettings(
            hasCompletedOnboarding: true,
            baseline: .activeWalker,
            preferredEnvironment: .outdoor,
            finishStyle: .continuous,
            distanceUnit: .km,
            userAge: 32,
            currentWeek: 4,
            currentSession: 2,
            currentDay: 6
        )
        container.mainContext.insert(settings)

        let samples = [
            WorkoutSession(date: .now.addingTimeInterval(-86400 * 6), day: 3, environment: .outdoor, durationSeconds: 1800, distanceMeters: 2660, jogDurationSeconds: 555, jogDistanceMeters: 1200, rpe: 5, jointCheck: .none, strengthCompleted: true),
            WorkoutSession(date: .now.addingTimeInterval(-86400 * 4), day: 4, environment: .treadmill, durationSeconds: 1830, distanceMeters: 2720, jogDurationSeconds: 600, jogDistanceMeters: 1300, rpe: 6, jointCheck: .none, strengthCompleted: true),
            WorkoutSession(date: .now.addingTimeInterval(-86400 * 2), day: 5, environment: .outdoor, durationSeconds: 1854, distanceMeters: 2810, jogDurationSeconds: 658, jogDistanceMeters: 1450, rpe: 6, jointCheck: .mildTightness, strengthCompleted: false)
        ]
        samples.forEach { container.mainContext.insert($0) }
        return container
    }
}
