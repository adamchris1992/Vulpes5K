import Foundation
import SwiftUI

enum BaselineLevel: String, Codable, CaseIterable, Sendable {
    case completeBeginner
    case activeWalker

    var title: String {
        switch self {
        case .completeBeginner: return "Complete Beginner / Joint-Sensitive"
        case .activeWalker: return "Active Walker / Occasional Jogger"
        }
    }

    var subtitle: String {
        switch self {
        case .completeBeginner: return "Starts at Day 1 with gentle 30s jog / 90s walk intervals."
        case .activeWalker: return "Starts at Day 1 with 30s jog / 90s walk intervals."
        }
    }
}

enum WorkoutEnvironment: String, Codable, CaseIterable, Sendable {
    case outdoor
    case treadmill

    var title: String {
        switch self {
        case .outdoor: return "Outdoor"
        case .treadmill: return "Treadmill"
        }
    }

    var icon: String {
        switch self {
        case .outdoor: return "figure.run"
        case .treadmill: return "figure.run.treadmill"
        }
    }
}

enum FinishStyle: String, Codable, CaseIterable, Sendable {
    case continuous
    case galloway

    var title: String {
        switch self {
        case .continuous: return "Continuous Run"
        case .galloway: return "Galloway Run-Walk-Run"
        }
    }

    var subtitle: String {
        switch self {
        case .continuous: return "Follows the 36-day progression to a continuous 5.0 km run."
        case .galloway: return "Structured run-walk intervals building to 5.0 km."
        }
    }
}

enum DistanceUnit: String, Codable, CaseIterable, Sendable {
    case km
    case mi

    var label: String { rawValue }

    var speedUnitLabel: String {
        switch self {
        case .km: return "kph"
        case .mi: return "mph"
        }
    }

    var weightUnitLabel: String {
        switch self {
        case .km: return "kg"
        case .mi: return "lbs"
        }
    }

    func format(meters: Double) -> String {
        switch self {
        case .km:
            return String(format: "%.2f km", meters / 1000.0)
        case .mi:
            return String(format: "%.2f mi", meters / 1609.344)
        }
    }

    func convert(meters: Double) -> Double {
        switch self {
        case .km: return meters / 1000.0
        case .mi: return meters / 1609.344
        }
    }

    func toMeters(_ value: Double) -> Double {
        switch self {
        case .km: return value * 1000.0
        case .mi: return value * 1609.344
        }
    }

    func speedFromKph(_ kph: Double) -> Double {
        switch self {
        case .km: return kph
        case .mi: return kph / 1.609344
        }
    }

    func kphFromSpeed(_ speed: Double) -> Double {
        switch self {
        case .km: return speed
        case .mi: return speed * 1.609344
        }
    }

    func weightFromKg(_ kg: Double) -> Double {
        switch self {
        case .km: return kg
        case .mi: return kg * 2.2046226218
        }
    }

    func kgFromWeight(_ weight: Double) -> Double {
        switch self {
        case .km: return weight
        case .mi: return weight / 2.2046226218
        }
    }

    static func feetAndInches(fromCm cm: Double) -> (feet: Int, inches: Int) {
        let totalInches = Int((cm / 2.54).rounded())
        return (totalInches / 12, totalInches % 12)
    }

    static func cm(fromFeet feet: Int, inches: Int) -> Double {
        Double(feet * 12 + inches) * 2.54
    }
}

enum JointCheck: String, Codable, CaseIterable, Sendable {
    case none = "None"
    case mildTightness = "Mild Tightness"
    case sharpPain = "Sharp Pain"

    var color: Color {
        switch self {
        case .none: return SZTheme.mint
        case .mildTightness: return SZTheme.amber
        case .sharpPain: return SZTheme.danger
        }
    }
}

enum TrainingPhase: String, Codable, CaseIterable, Sendable {
    case prep = "Prep"
    case tendonPrep = "Tendon Prep"
    case aerobicBase = "Aerobic Base"
    case enduranceBridge = "Endurance Bridge"
    case distanceMastery = "Distance Mastery"
    case treadmillIncline = "Treadmill Incline"

    var numberLabel: String {
        switch self {
        case .prep: return "Week 0"
        case .tendonPrep: return "Phase 1"
        case .aerobicBase: return "Phase 2"
        case .enduranceBridge: return "Phase 3"
        case .distanceMastery: return "Phase 4"
        case .treadmillIncline: return "Phase 5"
        }
    }
}

enum IntervalType: String, Codable, Sendable {
    case warmUp
    case jog
    case walk
    case coolDown

    var title: String {
        switch self {
        case .warmUp: return "Warm-Up"
        case .jog: return "Jog"
        case .walk: return "Walk"
        case .coolDown: return "Cool-Down"
        }
    }

    var shortTitle: String {
        switch self {
        case .warmUp: return "Warm"
        case .jog: return "Jog"
        case .walk: return "Walk"
        case .coolDown: return "Cool"
        }
    }

    var color: Color {
        switch self {
        case .warmUp, .coolDown: return SZTheme.mint
        case .jog: return SZTheme.danger
        case .walk: return SZTheme.iceBlue
        }
    }

    var cueAnnouncement: String {
        switch self {
        case .warmUp: return "Warm-up"
        case .jog: return "Jog"
        case .walk: return "Walk"
        case .coolDown: return "Cool-down"
        }
    }
}

struct WorkoutInterval: Identifiable, Hashable, Sendable {
    let id: UUID
    let type: IntervalType
    let durationSeconds: Int
    let distanceMeters: Double?
    let inclinePercent: Double

    init(
        id: UUID = UUID(),
        type: IntervalType,
        durationSeconds: Int = 0,
        distanceMeters: Double? = nil,
        inclinePercent: Double = 0.0
    ) {
        self.id = id
        self.type = type
        self.durationSeconds = durationSeconds
        self.distanceMeters = distanceMeters
        self.inclinePercent = min(15.0, max(0.0, inclinePercent))
    }
}

struct SessionTemplate: Identifiable, Hashable, Sendable {
    let id: String
    let day: Int
    let phase: TrainingPhase
    let summary: String
    let intervals: [WorkoutInterval]
    let runIntervals: Int
    let walkIntervals: Int
    let runSecondsPerInterval: Int
    let walkSecondsPerInterval: Int
    let estimatedDistanceKm: Double
    let isDistanceGoal: Bool
    let targetDistanceMeters: Double?

    var totalDurationSeconds: Int {
        intervals.reduce(0) { $0 + $1.durationSeconds }
    }

    var activeDurationSeconds: Int {
        intervals
            .filter { $0.type == .jog || $0.type == .walk }
            .reduce(0) { $0 + $1.durationSeconds }
    }

    var totalRunSeconds: Int {
        runIntervals * runSecondsPerInterval
    }

    var totalWalkSeconds: Int {
        walkIntervals * walkSecondsPerInterval
    }

    var mainIntervalsCount: Int {
        intervals.filter { $0.type == .jog || $0.type == .walk }.count
    }

    var isInclinePhase: Bool {
        day >= 37
    }

    var hasDistanceSegments: Bool {
        intervals.contains { ($0.distanceMeters ?? 0) > 0 }
    }
}

struct DayScheduleSpec: Sendable {
    let day: Int
    let runIntervals: Int
    let walkIntervals: Int
    let runSeconds: Int
    let walkSeconds: Int
    let estimatedDistanceKm: Double
}

enum TrainingCurriculum {
    static let totalDays = 72
    static let flatPlanDays = 36
    static let warmUpSeconds = 5 * 60
    static let coolDownSeconds = 5 * 60
    static let goal5KMeters = 5000.0
    static let inclineSpeedKph = 5.0 * 1.609344 // 5.0 mph (8.04672 kph)

    static let schedule: [DayScheduleSpec] = [
        DayScheduleSpec(day: 1,  runIntervals: 15, walkIntervals: 15, runSeconds: 30,   walkSeconds: 90, estimatedDistanceKm: 2.515),
        DayScheduleSpec(day: 2,  runIntervals: 16, walkIntervals: 15, runSeconds: 31,   walkSeconds: 87, estimatedDistanceKm: 2.567),
        DayScheduleSpec(day: 3,  runIntervals: 15, walkIntervals: 14, runSeconds: 37,   walkSeconds: 91, estimatedDistanceKm: 2.664),
        DayScheduleSpec(day: 4,  runIntervals: 15, walkIntervals: 14, runSeconds: 40,   walkSeconds: 88, estimatedDistanceKm: 2.718),
        DayScheduleSpec(day: 5,  runIntervals: 14, walkIntervals: 13, runSeconds: 47,   walkSeconds: 92, estimatedDistanceKm: 2.807),
        DayScheduleSpec(day: 6,  runIntervals: 14, walkIntervals: 13, runSeconds: 50,   walkSeconds: 89, estimatedDistanceKm: 2.858),
        DayScheduleSpec(day: 7,  runIntervals: 14, walkIntervals: 13, runSeconds: 54,   walkSeconds: 86, estimatedDistanceKm: 2.939),
        DayScheduleSpec(day: 8,  runIntervals: 13, walkIntervals: 12, runSeconds: 62,   walkSeconds: 90, estimatedDistanceKm: 3.009),
        DayScheduleSpec(day: 9,  runIntervals: 13, walkIntervals: 12, runSeconds: 66,   walkSeconds: 86, estimatedDistanceKm: 3.071),
        DayScheduleSpec(day: 10, runIntervals: 12, walkIntervals: 11, runSeconds: 76,   walkSeconds: 91, estimatedDistanceKm: 3.157),
        DayScheduleSpec(day: 11, runIntervals: 12, walkIntervals: 11, runSeconds: 80,   walkSeconds: 87, estimatedDistanceKm: 3.215),
        DayScheduleSpec(day: 12, runIntervals: 11, walkIntervals: 10, runSeconds: 92,   walkSeconds: 92, estimatedDistanceKm: 3.290),
        DayScheduleSpec(day: 13, runIntervals: 11, walkIntervals: 10, runSeconds: 97,   walkSeconds: 88, estimatedDistanceKm: 3.368),
        DayScheduleSpec(day: 14, runIntervals: 11, walkIntervals: 10, runSeconds: 101,  walkSeconds: 84, estimatedDistanceKm: 3.422),
        DayScheduleSpec(day: 15, runIntervals: 10, walkIntervals: 9,  runSeconds: 116,  walkSeconds: 89, estimatedDistanceKm: 3.488),
        DayScheduleSpec(day: 16, runIntervals: 10, walkIntervals: 9,  runSeconds: 122,  walkSeconds: 85, estimatedDistanceKm: 3.582),
        DayScheduleSpec(day: 17, runIntervals: 9,  walkIntervals: 8,  runSeconds: 141,  walkSeconds: 90, estimatedDistanceKm: 3.641),
        DayScheduleSpec(day: 18, runIntervals: 9,  walkIntervals: 8,  runSeconds: 146,  walkSeconds: 85, estimatedDistanceKm: 3.697),
        DayScheduleSpec(day: 19, runIntervals: 9,  walkIntervals: 8,  runSeconds: 152,  walkSeconds: 80, estimatedDistanceKm: 3.773),
        DayScheduleSpec(day: 20, runIntervals: 8,  walkIntervals: 7,  runSeconds: 178,  walkSeconds: 86, estimatedDistanceKm: 3.856),
        DayScheduleSpec(day: 21, runIntervals: 8,  walkIntervals: 7,  runSeconds: 184,  walkSeconds: 81, estimatedDistanceKm: 3.924),
        DayScheduleSpec(day: 22, runIntervals: 7,  walkIntervals: 6,  runSeconds: 217,  walkSeconds: 88, estimatedDistanceKm: 3.985),
        DayScheduleSpec(day: 23, runIntervals: 7,  walkIntervals: 6,  runSeconds: 225,  walkSeconds: 81, estimatedDistanceKm: 4.064),
        DayScheduleSpec(day: 24, runIntervals: 7,  walkIntervals: 6,  runSeconds: 232,  walkSeconds: 74, estimatedDistanceKm: 4.126),
        DayScheduleSpec(day: 25, runIntervals: 6,  walkIntervals: 5,  runSeconds: 279,  walkSeconds: 82, estimatedDistanceKm: 4.200),
        DayScheduleSpec(day: 26, runIntervals: 6,  walkIntervals: 5,  runSeconds: 288,  walkSeconds: 74, estimatedDistanceKm: 4.276),
        DayScheduleSpec(day: 27, runIntervals: 5,  walkIntervals: 4,  runSeconds: 355,  walkSeconds: 82, estimatedDistanceKm: 4.334),
        DayScheduleSpec(day: 28, runIntervals: 5,  walkIntervals: 4,  runSeconds: 366,  walkSeconds: 72, estimatedDistanceKm: 4.412),
        DayScheduleSpec(day: 29, runIntervals: 4,  walkIntervals: 3,  runSeconds: 470,  walkSeconds: 84, estimatedDistanceKm: 4.484),
        DayScheduleSpec(day: 30, runIntervals: 4,  walkIntervals: 3,  runSeconds: 483,  walkSeconds: 70, estimatedDistanceKm: 4.553),
        DayScheduleSpec(day: 31, runIntervals: 4,  walkIntervals: 3,  runSeconds: 496,  walkSeconds: 57, estimatedDistanceKm: 4.626),
        DayScheduleSpec(day: 32, runIntervals: 3,  walkIntervals: 2,  runSeconds: 678,  walkSeconds: 66, estimatedDistanceKm: 4.694),
        DayScheduleSpec(day: 33, runIntervals: 3,  walkIntervals: 2,  runSeconds: 695,  walkSeconds: 47, estimatedDistanceKm: 4.765),
        DayScheduleSpec(day: 34, runIntervals: 2,  walkIntervals: 1,  runSeconds: 1068, walkSeconds: 54, estimatedDistanceKm: 4.835),
        DayScheduleSpec(day: 35, runIntervals: 2,  walkIntervals: 1,  runSeconds: 1093, walkSeconds: 15, estimatedDistanceKm: 4.903),
        DayScheduleSpec(day: 36, runIntervals: 1,  walkIntervals: 0,  runSeconds: 2237, walkSeconds: 0,  estimatedDistanceKm: 5.000),
    ]

    static func generatePlan() -> [SessionTemplate] {
        let flatDays = schedule.map { buildDay($0) }
        let inclineDays = (37...totalDays).map { buildInclineDay($0) }
        return flatDays + inclineDays
    }

    static func session(day: Int) -> SessionTemplate {
        let clampedDay = max(1, min(totalDays, day))
        if clampedDay <= flatPlanDays {
            return buildDay(schedule[clampedDay - 1])
        }
        return buildInclineDay(clampedDay)
    }

    static func inclinePercent(for day: Int) -> Double {
        switch day {
        case 37...42: return 0.5
        case 43...48: return 1.0
        case 49...54: return 1.5
        case 55...60: return 2.0
        case 61...66: return 2.5
        case 67...72: return 3.0
        default: return 0.0
        }
    }

    static func phase(for day: Int) -> TrainingPhase {
        switch day {
        case 1...9: return .tendonPrep
        case 10...18: return .aerobicBase
        case 19...27: return .enduranceBridge
        case 28...36: return .distanceMastery
        default: return .treadmillIncline
        }
    }

    static func formatIntervalDuration(_ seconds: Int) -> String {
        if seconds < 60 {
            return "\(seconds)s"
        }
        let mins = seconds / 60
        let secs = seconds % 60
        return String(format: "%d:%02d", mins, secs)
    }

    static func zone2CeilingBPM(age: Int?) -> Int? {
        guard let age, age > 10, age < 100 else { return nil }
        let maxHR = 220 - age
        return Int((Double(maxHR) * 0.75).rounded())
    }

    static func zone2FloorBPM(age: Int?) -> Int? {
        guard let age, age > 10, age < 100 else { return nil }
        let maxHR = 220 - age
        return Int((Double(maxHR) * 0.70).rounded())
    }

    private static func buildDay(_ spec: DayScheduleSpec) -> SessionTemplate {
        var core: [WorkoutInterval] = []
        core.reserveCapacity(spec.runIntervals + spec.walkIntervals)
        for i in 0..<spec.runIntervals {
            core.append(WorkoutInterval(type: .jog, durationSeconds: spec.runSeconds))
            if i < spec.walkIntervals {
                core.append(WorkoutInterval(type: .walk, durationSeconds: spec.walkSeconds))
            }
        }

        let summary: String
        if spec.walkIntervals == 0 {
            summary = "\(formatIntervalDuration(spec.runSeconds)) continuous jog (5.0 km)"
        } else if spec.runIntervals == spec.walkIntervals {
            summary = "\(formatIntervalDuration(spec.runSeconds)) jog / \(formatIntervalDuration(spec.walkSeconds)) walk × \(spec.runIntervals)"
        } else {
            summary = "\(formatIntervalDuration(spec.runSeconds)) jog / \(formatIntervalDuration(spec.walkSeconds)) walk (\(spec.runIntervals)J/\(spec.walkIntervals)W)"
        }

        let isGoalDay = spec.day == flatPlanDays
        return SessionTemplate(
            id: "d\(spec.day)",
            day: spec.day,
            phase: phase(for: spec.day),
            summary: summary,
            intervals: wrapWithWarmUpAndCoolDown(core),
            runIntervals: spec.runIntervals,
            walkIntervals: spec.walkIntervals,
            runSecondsPerInterval: spec.runSeconds,
            walkSecondsPerInterval: spec.walkSeconds,
            estimatedDistanceKm: spec.estimatedDistanceKm,
            isDistanceGoal: isGoalDay,
            targetDistanceMeters: isGoalDay ? goal5KMeters : nil
        )
    }

    private static func buildInclineDay(_ day: Int) -> SessionTemplate {
        let incline = inclinePercent(for: day)
        let summary = String(format: "5.0 km continuous • 5.0 mph • %.1f%% incline", incline)
        let interval = WorkoutInterval(
            type: .jog,
            durationSeconds: 0,
            distanceMeters: goal5KMeters,
            inclinePercent: incline
        )
        return SessionTemplate(
            id: "d\(day)",
            day: day,
            phase: .treadmillIncline,
            summary: summary,
            intervals: [interval],
            runIntervals: 1,
            walkIntervals: 0,
            runSecondsPerInterval: 0,
            walkSecondsPerInterval: 0,
            estimatedDistanceKm: 5.0,
            isDistanceGoal: true,
            targetDistanceMeters: goal5KMeters
        )
    }

    private static func wrapWithWarmUpAndCoolDown(_ core: [WorkoutInterval]) -> [WorkoutInterval] {
        var result: [WorkoutInterval] = [
            WorkoutInterval(type: .warmUp, durationSeconds: warmUpSeconds)
        ]
        result.append(contentsOf: core)
        result.append(WorkoutInterval(type: .coolDown, durationSeconds: coolDownSeconds))
        return result
    }
}

enum BiologicalSex: String, Codable, CaseIterable, Sendable {
    case male
    case female

    var title: String {
        switch self {
        case .male: return "Male"
        case .female: return "Female"
        }
    }

    var bmrConstant: Double {
        switch self {
        case .male: return 5.0
        case .female: return -161.0
        }
    }
}

enum CalorieCalculator: Sendable {
    static let defaultWalkSpeedMph: Double = 2.5
    static let defaultJogSpeedMph: Double = 5.0
    static let defaultWalkSpeedKph: Double = defaultWalkSpeedMph * 1.609344 // 4.02336 kph
    static let defaultJogSpeedKph: Double = defaultJogSpeedMph * 1.609344   // 8.04672 kph
    private static let mphToMetersPerMin: Double = 26.8224

    /// Resting / BMR calories per minute using Mifflin-St Jeor.
    /// When `sex` is nil, uses the neutral midpoint (-78).
    static func restingKcalPerMinute(
        weightKg: Double?,
        heightCm: Double?,
        age: Int?,
        sex: BiologicalSex? = nil
    ) -> Double {
        let weight = max(30.0, weightKg ?? 70.0)
        let height = max(100.0, heightCm ?? 170.0)
        let years = max(13, min(100, age ?? 35))
        let sexConstant = sex?.bmrConstant ?? -78.0
        let bmrPerDay = max(800.0, 10.0 * weight + 6.25 * height - 5.0 * Double(years) + sexConstant)
        return bmrPerDay / 1440.0
    }

    /// Segment-level ACSM VO2 in mL/kg/min.
    static func acsmVO2(
        intervalType: IntervalType,
        speedMph: Double,
        inclinePercent: Double = 0.0
    ) -> Double {
        guard speedMph > 0 else { return 3.5 }
        let speedMPerMin = speedMph * mphToMetersPerMin
        let grade = min(0.15, max(0.0, inclinePercent / 100.0))
        switch intervalType {
        case .jog:
            return 0.2 * speedMPerMin + 0.9 * speedMPerMin * grade + 3.5
        case .warmUp, .walk, .coolDown:
            return 0.1 * speedMPerMin + 1.8 * speedMPerMin * grade + 3.5
        }
    }

    /// Net (Active) kcal/min: ((vo2 - 3.5) * weightKg) / 200.0
    static func activeKcalPerMinute(
        intervalType: IntervalType,
        speedMph: Double,
        inclinePercent: Double = 0.0,
        weightKg: Double?
    ) -> Double {
        guard speedMph > 0 else { return 0.0 }
        let weight = max(30.0, weightKg ?? 70.0)
        let vo2 = acsmVO2(intervalType: intervalType, speedMph: speedMph, inclinePercent: inclinePercent)
        return max(0.0, ((vo2 - 3.5) * weight) / 200.0)
    }

    /// Gross (Total) kcal/min from ACSM VO2 equation: (vo2 * weightKg) / 200.0
    static func grossKcalPerMinute(
        intervalType: IntervalType,
        speedMph: Double,
        inclinePercent: Double = 0.0,
        weightKg: Double?
    ) -> Double {
        let weight = max(30.0, weightKg ?? 70.0)
        let vo2 = acsmVO2(intervalType: intervalType, speedMph: speedMph, inclinePercent: inclinePercent)
        return (vo2 * weight) / 200.0
    }

    /// Total calories per minute combining ACSM Net (Active) burn plus Mifflin-St Jeor resting burn.
    static func kcalPerMinute(
        intervalType: IntervalType,
        speedKph: Double,
        inclinePercent: Double = 0.0,
        weightKg: Double?,
        heightCm: Double?,
        age: Int?,
        sex: BiologicalSex? = nil
    ) -> Double {
        let restingPerMin = restingKcalPerMinute(weightKg: weightKg, heightCm: heightCm, age: age, sex: sex)
        guard speedKph > 0 else { return restingPerMin }
        let speedMph = speedKph / 1.609344
        let activePerMin = activeKcalPerMinute(
            intervalType: intervalType,
            speedMph: speedMph,
            inclinePercent: inclinePercent,
            weightKg: weightKg
        )
        return activePerMin + restingPerMin
    }

    /// Evaluates active (net) calories per segment and adds resting burn once across total session minutes.
    static func estimatedSessionCalories(
        for intervals: [WorkoutInterval],
        finishStyle: FinishStyle = .continuous,
        walkSpeedKph: Double?,
        jogSpeedKph: Double?,
        weightKg: Double?,
        heightCm: Double?,
        age: Int?,
        sex: BiologicalSex? = nil
    ) -> (active: Double, total: Double) {
        let effectiveWalkKph = (walkSpeedKph ?? 0) > 0 ? walkSpeedKph! : defaultWalkSpeedKph
        let effectiveJogKph = (jogSpeedKph ?? 0) > 0 ? jogSpeedKph! : defaultJogSpeedKph
        let walkMph = effectiveWalkKph / 1.609344
        let jogMph = effectiveJogKph / 1.609344

        var activeTotal = 0.0
        var totalMinutes = 0.0

        for interval in intervals {
            if let distMeters = interval.distanceMeters, distMeters > 0 {
                if finishStyle == .galloway {
                    let avgSpeedMps = (0.9 * effectiveJogKph + 0.1 * effectiveWalkKph) * 1000.0 / 3600.0
                    let segmentMinutes = (distMeters / max(0.1, avgSpeedMps)) / 60.0
                    let jogNet = activeKcalPerMinute(
                        intervalType: .jog,
                        speedMph: jogMph,
                        inclinePercent: interval.inclinePercent,
                        weightKg: weightKg
                    )
                    let walkNet = activeKcalPerMinute(
                        intervalType: .walk,
                        speedMph: walkMph,
                        inclinePercent: interval.inclinePercent,
                        weightKg: weightKg
                    )
                    activeTotal += (0.9 * jogNet + 0.1 * walkNet) * segmentMinutes
                    totalMinutes += segmentMinutes
                } else {
                    let speedMps = effectiveJogKph * 1000.0 / 3600.0
                    let segmentMinutes = (distMeters / max(0.1, speedMps)) / 60.0
                    let jogNet = activeKcalPerMinute(
                        intervalType: .jog,
                        speedMph: jogMph,
                        inclinePercent: interval.inclinePercent,
                        weightKg: weightKg
                    )
                    activeTotal += jogNet * segmentMinutes
                    totalMinutes += segmentMinutes
                }
            } else {
                let speedMph = (interval.type == .jog) ? jogMph : walkMph
                let segmentMinutes = Double(interval.durationSeconds) / 60.0
                let net = activeKcalPerMinute(
                    intervalType: interval.type,
                    speedMph: speedMph,
                    inclinePercent: interval.inclinePercent,
                    weightKg: weightKg
                )
                activeTotal += net * segmentMinutes
                totalMinutes += segmentMinutes
            }
        }

        let restingPerMin = restingKcalPerMinute(weightKg: weightKg, heightCm: heightCm, age: age, sex: sex)
        return (active: activeTotal, total: activeTotal + restingPerMin * totalMinutes)
    }

    static func estimatedCalories(
        for intervals: [WorkoutInterval],
        finishStyle: FinishStyle = .continuous,
        walkSpeedKph: Double?,
        jogSpeedKph: Double?,
        weightKg: Double?,
        heightCm: Double?,
        age: Int?,
        sex: BiologicalSex? = nil
    ) -> Double {
        estimatedSessionCalories(
            for: intervals,
            finishStyle: finishStyle,
            walkSpeedKph: walkSpeedKph,
            jogSpeedKph: jogSpeedKph,
            weightKg: weightKg,
            heightCm: heightCm,
            age: age,
            sex: sex
        ).total
    }
}
