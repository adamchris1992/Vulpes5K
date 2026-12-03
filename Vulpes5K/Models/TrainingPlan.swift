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
        case .completeBeginner: return "Starts with Week 0: 3 sessions of 20-min brisk walking to prepare joints."
        case .activeWalker: return "Starts directly at Week 1 with 30s jog / 90s walk intervals."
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
        case .continuous: return "Builds to non-stop running in Weeks 11–12."
        case .galloway: return "Structured 9 min jog / 1 min walk intervals through the 5.0 km finish."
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
        case .jog: return "Easy Jog"
        case .walk: return "Recovery Walk"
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
        case .warmUp: return "Warm up brisk walk"
        case .jog: return "Easy jog"
        case .walk: return "Walk"
        case .coolDown: return "Cool down brisk walk"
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
    let week: Int
    let sessionNumber: Int
    let phase: TrainingPhase
    let summary: String
    let intervals: [WorkoutInterval]
    let isDistanceGoal: Bool
    let targetDistanceMeters: Double?

    var totalDurationSeconds: Int {
        intervals.reduce(0) { $0 + $1.durationSeconds }
    }

    var mainIntervalsCount: Int {
        intervals.filter { $0.type == .jog || $0.type == .walk }.count
    }

    var isInclinePhase: Bool {
        week >= 13
    }

    var hasDistanceSegments: Bool {
        intervals.contains { ($0.distanceMeters ?? 0) > 0 }
    }
}

struct WeekPlan: Identifiable, Hashable, Sendable {
    var id: Int { week }
    let week: Int
    let phase: TrainingPhase
    let title: String
    let summary: String
    let sessions: [SessionTemplate]
}

enum TrainingCurriculum {
    static let warmUpSeconds = 5 * 60
    static let coolDownSeconds = 5 * 60
    static let goal5KMeters = 5000.0

    static func generatePlan(includeWeekZero: Bool, finishStyle: FinishStyle) -> [WeekPlan] {
        var weeks: [WeekPlan] = []
        if includeWeekZero {
            weeks.append(weekZero())
        }
        for week in 1...12 {
            weeks.append(buildWeek(week, finishStyle: finishStyle))
        }
        for week in 13...20 {
            weeks.append(buildInclineWeek(week, finishStyle: finishStyle))
        }
        return weeks
    }

    static func session(week: Int, sessionNumber: Int, finishStyle: FinishStyle) -> SessionTemplate {
        let clampedWeek = max(0, min(20, week))
        let clampedSession = max(1, min(3, sessionNumber))
        let weekPlan: WeekPlan
        if clampedWeek == 0 {
            weekPlan = weekZero()
        } else if clampedWeek <= 12 {
            weekPlan = buildWeek(clampedWeek, finishStyle: finishStyle)
        } else {
            weekPlan = buildInclineWeek(clampedWeek, finishStyle: finishStyle)
        }
        return weekPlan.sessions[clampedSession - 1]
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

    private static func weekZero() -> WeekPlan {
        let intervals = wrapWithWarmUpAndCoolDown([
            WorkoutInterval(type: .walk, durationSeconds: 20 * 60)
        ])
        let sessions = (1...3).map { num in
            SessionTemplate(
                id: "w0-s\(num)",
                week: 0,
                sessionNumber: num,
                phase: .prep,
                summary: "20 min brisk walk",
                intervals: intervals,
                isDistanceGoal: false,
                targetDistanceMeters: nil
            )
        }
        return WeekPlan(
            week: 0,
            phase: .prep,
            title: "Brisk Walk Prep",
            summary: "20 min brisk walk × 3",
            sessions: sessions
        )
    }

    private static func buildWeek(_ week: Int, finishStyle: FinishStyle) -> WeekPlan {
        let (phase, title, summary, coreIntervals, isDistanceGoal): (TrainingPhase, String, String, [WorkoutInterval], Bool) = {
            switch week {
            case 1:
                return (.tendonPrep, "Week 1", "30s jog / 90s walk × 8", repeated(jog: 30, walk: 90, count: 8), false)
            case 2:
                return (.tendonPrep, "Week 2", "45s jog / 75s walk × 8", repeated(jog: 45, walk: 75, count: 8), false)
            case 3:
                return (.tendonPrep, "Week 3", "60s jog / 60s walk × 10", repeated(jog: 60, walk: 60, count: 10), false)
            case 4:
                return (.aerobicBase, "Week 4", "90s jog / 60s walk × 8", repeated(jog: 90, walk: 60, count: 8), false)
            case 5:
                return (.aerobicBase, "Week 5", "2 min jog / 60s walk × 8", repeated(jog: 120, walk: 60, count: 8), false)
            case 6:
                return (.aerobicBase, "Week 6", "3 min jog / 60s walk × 6", repeated(jog: 180, walk: 60, count: 6), false)
            case 7:
                return (.enduranceBridge, "Week 7", "5 min jog / 90s walk × 4", repeated(jog: 300, walk: 90, count: 4), false)
            case 8:
                return (.enduranceBridge, "Week 8", "8 min jog / 90s walk × 3", repeated(jog: 480, walk: 90, count: 3), false)
            case 9:
                return (.enduranceBridge, "Week 9", "12 min jog / 2 min walk × 2", repeated(jog: 720, walk: 120, count: 2), false)
            case 10:
                return (.distanceMastery, "Week 10", "15 min jog / 2 min walk / 15 min jog", [
                    WorkoutInterval(type: .jog, durationSeconds: 15 * 60),
                    WorkoutInterval(type: .walk, durationSeconds: 2 * 60),
                    WorkoutInterval(type: .jog, durationSeconds: 15 * 60)
                ], false)
            case 11:
                if finishStyle == .galloway {
                    return (.distanceMastery, "Week 11", "9 min jog / 1 min walk × 3", repeated(jog: 9 * 60, walk: 60, count: 3), false)
                } else {
                    return (.distanceMastery, "Week 11", "25 min continuous jog", [
                        WorkoutInterval(type: .jog, durationSeconds: 25 * 60)
                    ], false)
                }
            default:
                // Week 12: Open-ended until 5.0 km is reached
                if finishStyle == .galloway {
                    return (.distanceMastery, "Week 12 (5K Goal)", "9 min jog / 1 min walk until 5.0 km", repeated(jog: 9 * 60, walk: 60, count: 6), true)
                } else {
                    return (.distanceMastery, "Week 12 (5K Goal)", "Continuous jog until 5.0 km", [
                        WorkoutInterval(type: .jog, durationSeconds: 60 * 60)
                    ], true)
                }
            }
        }()

        let wrapped = wrapWithWarmUpAndCoolDown(coreIntervals)
        let sessions = (1...3).map { num in
            SessionTemplate(
                id: "w\(week)-s\(num)",
                week: week,
                sessionNumber: num,
                phase: phase,
                summary: summary,
                intervals: wrapped,
                isDistanceGoal: isDistanceGoal,
                targetDistanceMeters: isDistanceGoal ? goal5KMeters : nil
            )
        }

        return WeekPlan(
            week: week,
            phase: phase,
            title: title,
            summary: summary,
            sessions: sessions
        )
    }

    private static func repeated(jog: Int, walk: Int, count: Int) -> [WorkoutInterval] {
        var result: [WorkoutInterval] = []
        result.reserveCapacity(count * 2)
        for _ in 0..<count {
            result.append(WorkoutInterval(type: .jog, durationSeconds: jog))
            result.append(WorkoutInterval(type: .walk, durationSeconds: walk))
        }
        return result
    }

    private static func wrapWithWarmUpAndCoolDown(_ core: [WorkoutInterval]) -> [WorkoutInterval] {
        var result: [WorkoutInterval] = [
            WorkoutInterval(type: .warmUp, durationSeconds: warmUpSeconds)
        ]
        result.append(contentsOf: core)
        result.append(WorkoutInterval(type: .coolDown, durationSeconds: coolDownSeconds))
        return result
    }

    private static func hillSegment(km: Double, incline: Double) -> WorkoutInterval {
        WorkoutInterval(
            type: .jog,
            durationSeconds: 0,
            distanceMeters: km * 1000.0,
            inclinePercent: incline
        )
    }

    private static func repeatedHill(peakKm: Double, peakIncline: Double, flatKm: Double, count: Int) -> [WorkoutInterval] {
        var result: [WorkoutInterval] = []
        result.reserveCapacity(count * 2)
        for _ in 0..<count {
            result.append(hillSegment(km: peakKm, incline: peakIncline))
            result.append(hillSegment(km: flatKm, incline: 0.0))
        }
        return result
    }

    private static func buildInclineWeek(_ week: Int, finishStyle: FinishStyle) -> WeekPlan {
        let styleSuffix = finishStyle == .galloway ? " • Galloway 9:1" : ""
        let (title, summary, s1Incline, s2Summary, s2Segments): (String, String, Double, String, [WorkoutInterval]) = {
            switch week {
            case 13:
                let s2 = [hillSegment(km: 1.0, incline: 0.0)]
                    + repeatedHill(peakKm: 0.5, peakIncline: 2.0, flatKm: 0.25, count: 4)
                    + [hillSegment(km: 1.0, incline: 0.0)]
                return ("Week 13", "Steady 1.0% / Rolling 2.0%\(styleSuffix)", 1.0, "Rolling 2.0% Hills (5.0 km)\(styleSuffix)", s2)
            case 14:
                let s2 = [hillSegment(km: 1.0, incline: 0.0)]
                    + repeatedHill(peakKm: 0.5, peakIncline: 3.0, flatKm: 0.25, count: 4)
                    + [hillSegment(km: 1.0, incline: 0.0)]
                return ("Week 14", "Steady 1.5% / Rolling 3.0%\(styleSuffix)", 1.5, "Rolling 3.0% Hills (5.0 km)\(styleSuffix)", s2)
            case 15:
                let s2 = [hillSegment(km: 0.75, incline: 0.0)]
                    + repeatedHill(peakKm: 0.5, peakIncline: 4.0, flatKm: 0.25, count: 5)
                    + [hillSegment(km: 0.5, incline: 0.0)]
                return ("Week 15", "Steady 2.0% / Rolling 4.0%\(styleSuffix)", 2.0, "Rolling 4.0% Hills (5.0 km)\(styleSuffix)", s2)
            case 16:
                let s2 = [hillSegment(km: 1.0, incline: 0.0)]
                    + repeatedHill(peakKm: 0.5, peakIncline: 3.0, flatKm: 0.5, count: 3)
                    + [hillSegment(km: 1.0, incline: 0.0)]
                return ("Week 16 • Deload", "Deload: 1.5% / Rolling 3.0%\(styleSuffix)", 1.5, "Deload Rolling 3.0% (5.0 km)\(styleSuffix)", s2)
            case 17:
                let s2 = [hillSegment(km: 0.75, incline: 0.0)]
                    + repeatedHill(peakKm: 0.5, peakIncline: 5.0, flatKm: 0.25, count: 5)
                    + [hillSegment(km: 0.5, incline: 0.0)]
                return ("Week 17", "Steady 2.5% / Rolling 5.0%\(styleSuffix)", 2.5, "Rolling 5.0% Hills (5.0 km)\(styleSuffix)", s2)
            case 18:
                let s2 = [hillSegment(km: 0.75, incline: 0.0)]
                    + repeatedHill(peakKm: 0.6, peakIncline: 6.0, flatKm: 0.3, count: 4)
                    + [hillSegment(km: 0.65, incline: 0.0)]
                return ("Week 18", "Steady 3.0% / Rolling 6.0%\(styleSuffix)", 3.0, "Rolling 6.0% Hills (5.0 km)\(styleSuffix)", s2)
            case 19:
                let s2 = [hillSegment(km: 0.75, incline: 0.0)]
                    + repeatedHill(peakKm: 0.5, peakIncline: 7.0, flatKm: 0.4, count: 4)
                    + [hillSegment(km: 0.65, incline: 0.0)]
                return ("Week 19", "Steady 3.5% / Rolling 7.0%\(styleSuffix)", 3.5, "Rolling 7.0% Hills (5.0 km)\(styleSuffix)", s2)
            default: // Week 20 Peak
                let s2 = [
                    hillSegment(km: 0.5, incline: 0.0),
                    hillSegment(km: 0.5, incline: 3.0),
                    hillSegment(km: 0.2, incline: 0.0),
                    hillSegment(km: 0.5, incline: 5.0),
                    hillSegment(km: 0.2, incline: 0.0),
                    hillSegment(km: 0.5, incline: 8.0),
                    hillSegment(km: 0.2, incline: 0.0),
                    hillSegment(km: 0.5, incline: 5.0),
                    hillSegment(km: 0.2, incline: 0.0),
                    hillSegment(km: 0.5, incline: 3.0),
                    hillSegment(km: 1.2, incline: 0.0)
                ]
                return ("Week 20 • Peak", "Steady 4.0% / Hill Pyramid 8.0%\(styleSuffix)", 4.0, "Hill Pyramid 3%→8%→3% (5.0 km)\(styleSuffix)", s2)
            }
        }()

        let s1 = SessionTemplate(
            id: "w\(week)-s1",
            week: week,
            sessionNumber: 1,
            phase: .treadmillIncline,
            summary: String(format: "Steady Hill %.1f%% (5.0 km)\(styleSuffix)", s1Incline),
            intervals: [hillSegment(km: 5.0, incline: s1Incline)],
            isDistanceGoal: true,
            targetDistanceMeters: goal5KMeters
        )
        let s2 = SessionTemplate(
            id: "w\(week)-s2",
            week: week,
            sessionNumber: 2,
            phase: .treadmillIncline,
            summary: s2Summary,
            intervals: s2Segments,
            isDistanceGoal: true,
            targetDistanceMeters: goal5KMeters
        )
        let s3 = SessionTemplate(
            id: "w\(week)-s3",
            week: week,
            sessionNumber: 3,
            phase: .treadmillIncline,
            summary: "Flat Recovery 0.0% (5.0 km)\(styleSuffix)",
            intervals: [hillSegment(km: 5.0, incline: 0.0)],
            isDistanceGoal: true,
            targetDistanceMeters: goal5KMeters
        )

        return WeekPlan(
            week: week,
            phase: .treadmillIncline,
            title: title,
            summary: summary,
            sessions: [s1, s2, s3]
        )
    }
}

struct StrengthExercise: Identifiable, Sendable {
    let id: Int
    let name: String
    let durationSeconds: Int
    let symbolName: String
    let instruction: String
    let switchHalfway: Bool

    static let routine: [StrengthExercise] = [
        StrengthExercise(
            id: 1,
            name: "Single-Leg Calf Raises",
            durationSeconds: 45,
            symbolName: "figure.step.training",
            instruction: "Rise onto the ball of one foot with control. Switch legs at the halfway cue.",
            switchHalfway: true
        ),
        StrengthExercise(
            id: 2,
            name: "Glute Bridges",
            durationSeconds: 45,
            symbolName: "figure.core.training",
            instruction: "Lie on your back, knees bent. Drive through heels to lift hips level.",
            switchHalfway: false
        ),
        StrengthExercise(
            id: 3,
            name: "Wall Sit",
            durationSeconds: 45,
            symbolName: "figure.strengthtraining.functional",
            instruction: "Slide down a wall until thighs are parallel to the floor. Keep knees over ankles.",
            switchHalfway: false
        ),
        StrengthExercise(
            id: 4,
            name: "Tibialis Wall Raises",
            durationSeconds: 45,
            symbolName: "figure.walk",
            instruction: "Lean your back against a wall, heels 12 inches out, and pull toes toward shins.",
            switchHalfway: false
        )
    ]
}

enum CalorieCalculator: Sendable {
    static let defaultWalkSpeedKph: Double = 2.5 * 1.609344 // 2.5 mph (4.02336 kph)
    static let defaultJogSpeedKph: Double = 5.0 * 1.609344  // 5.0 mph (8.04672 kph)

    /// Estimates calories burned per minute using ACSM walking/running VO2 equations
    /// (with treadmill incline grade) scaled by Mifflin-St Jeor resting metabolic rate.
    static func kcalPerMinute(
        intervalType: IntervalType,
        speedKph: Double,
        inclinePercent: Double = 0.0,
        weightKg: Double?,
        heightCm: Double?,
        age: Int?
    ) -> Double {
        let weight = max(30.0, weightKg ?? 70.0)
        let height = max(100.0, heightCm ?? 170.0)
        let years = max(13, min(100, age ?? 35))

        let restingKcalPerDay = max(800.0, 10.0 * weight + 6.25 * height - 5.0 * Double(years) - 78.0)
        let restingKcalPerMin = restingKcalPerDay / 1440.0

        guard speedKph > 0 else { return restingKcalPerMin }

        let speedMetersPerMin = speedKph * 1000.0 / 60.0
        let grade = min(0.15, max(0.0, inclinePercent / 100.0))
        let vo2: Double
        switch intervalType {
        case .jog:
            vo2 = 3.5 + (0.2 * speedMetersPerMin) + (0.9 * speedMetersPerMin * grade)
        case .warmUp, .walk, .coolDown:
            vo2 = 3.5 + (0.1 * speedMetersPerMin) + (1.8 * speedMetersPerMin * grade)
        }
        let met = max(1.0, vo2 / 3.5)
        return met * restingKcalPerMin
    }

    static func estimatedCalories(
        for intervals: [WorkoutInterval],
        finishStyle: FinishStyle = .continuous,
        walkSpeedKph: Double?,
        jogSpeedKph: Double?,
        weightKg: Double?,
        heightCm: Double?,
        age: Int?
    ) -> Double {
        let effectiveWalkKph = (walkSpeedKph ?? 0) > 0 ? walkSpeedKph! : defaultWalkSpeedKph
        let effectiveJogKph = (jogSpeedKph ?? 0) > 0 ? jogSpeedKph! : defaultJogSpeedKph

        return intervals.reduce(0.0) { total, interval in
            if let distMeters = interval.distanceMeters, distMeters > 0 {
                if finishStyle == .galloway {
                    // Galloway 9:1 = 90% jog time, 10% walk time
                    let avgSpeedMps = (0.9 * effectiveJogKph + 0.1 * effectiveWalkKph) * 1000.0 / 3600.0
                    let totalMinutes = (distMeters / max(0.1, avgSpeedMps)) / 60.0
                    let jogRate = kcalPerMinute(
                        intervalType: .jog,
                        speedKph: effectiveJogKph,
                        inclinePercent: interval.inclinePercent,
                        weightKg: weightKg,
                        heightCm: heightCm,
                        age: age
                    )
                    let walkRate = kcalPerMinute(
                        intervalType: .walk,
                        speedKph: effectiveWalkKph,
                        inclinePercent: interval.inclinePercent,
                        weightKg: weightKg,
                        heightCm: heightCm,
                        age: age
                    )
                    return total + (0.9 * jogRate + 0.1 * walkRate) * totalMinutes
                } else {
                    let speedMps = effectiveJogKph * 1000.0 / 3600.0
                    let minutes = (distMeters / max(0.1, speedMps)) / 60.0
                    let rate = kcalPerMinute(
                        intervalType: .jog,
                        speedKph: effectiveJogKph,
                        inclinePercent: interval.inclinePercent,
                        weightKg: weightKg,
                        heightCm: heightCm,
                        age: age
                    )
                    return total + rate * minutes
                }
            }

            let speedKph = (interval.type == .jog) ? effectiveJogKph : effectiveWalkKph
            let rate = kcalPerMinute(
                intervalType: interval.type,
                speedKph: speedKph,
                inclinePercent: interval.inclinePercent,
                weightKg: weightKg,
                heightCm: heightCm,
                age: age
            )
            return total + rate * (Double(interval.durationSeconds) / 60.0)
        }
    }
}
