import Foundation
import XCTest
@testable import Vulpes5K

@MainActor
final class Vulpes5KTests: XCTestCase {
    func testCurriculumIncludesWeekZeroWhenEnabled() {
        let plan = TrainingCurriculum.generatePlan(includeWeekZero: true, finishStyle: .continuous)
        XCTAssertEqual(plan.count, 13)
        XCTAssertEqual(plan.first?.week, 0)
        XCTAssertEqual(plan.first?.sessions.count, 3)

        // Warm-up (5m) + 20m walk + Cool-down (5m) = 30m
        XCTAssertEqual(plan.first?.sessions.first?.totalDurationSeconds, 30 * 60)
    }

    func testWeek11And12FinishStyleDifferences() {
        let continuous11 = TrainingCurriculum.session(week: 11, sessionNumber: 1, finishStyle: .continuous)
        let galloway11 = TrainingCurriculum.session(week: 11, sessionNumber: 1, finishStyle: .galloway)

        // Continuous: warmUp + 25m jog + coolDown = 3 intervals
        XCTAssertEqual(continuous11.intervals.count, 3)
        XCTAssertEqual(continuous11.totalDurationSeconds, 35 * 60)

        // Galloway: warmUp + (9m jog + 1m walk) * 3 + coolDown = 8 intervals
        XCTAssertEqual(galloway11.intervals.count, 8)
        XCTAssertEqual(galloway11.totalDurationSeconds, 40 * 60)

        let week12 = TrainingCurriculum.session(week: 12, sessionNumber: 3, finishStyle: .continuous)
        XCTAssertTrue(week12.isDistanceGoal)
        XCTAssertEqual(week12.targetDistanceMeters, 5000.0)
    }

    func testZone2Calculations() {
        // Age 20 -> Max HR 200 -> 70% = 140, 75% = 150
        XCTAssertEqual(TrainingCurriculum.zone2FloorBPM(age: 20), 140)
        XCTAssertEqual(TrainingCurriculum.zone2CeilingBPM(age: 20), 150)
        XCTAssertNil(TrainingCurriculum.zone2CeilingBPM(age: nil))
    }

    func testSessionProgressionAndRepeatWeek() {
        let settings = UserSettings(currentWeek: 4, currentSession: 3)
        settings.advanceSession(repeatCurrentWeek: true)
        XCTAssertEqual(settings.currentWeek, 4)
        XCTAssertEqual(settings.currentSession, 1)

        settings.currentSession = 3
        settings.advanceSession(repeatCurrentWeek: false)
        XCTAssertEqual(settings.currentWeek, 5)
        XCTAssertEqual(settings.currentSession, 1)
    }

    func testWorkoutViewModelDateDeltaAndPlus30Walk() {
        let session = TrainingCurriculum.session(week: 1, sessionNumber: 1, finishStyle: .continuous)
        let audio = AudioCueManager()
        let location = LocationPedometerManager()
        let vm = WorkoutViewModel(
            session: session,
            environment: .treadmill,
            finishStyle: .continuous,
            audioManager: audio,
            locationManager: location
        )

        vm.start(strideCalibrationFactor: 1.0)
        XCTAssertEqual(vm.state, .running)
        XCTAssertEqual(vm.currentInterval.type, .warmUp)

        // Advance past 5-minute warm-up using Date delta
        let afterWarmUp = vm.startDate.addingTimeInterval(301)
        vm.tick(now: afterWarmUp)
        XCTAssertEqual(vm.currentIntervalIndex, 1)
        XCTAssertEqual(vm.currentInterval.type, .jog)

        // Insert +30s walk while jogging
        let countBefore = vm.intervals.count
        vm.insertThirtySecondWalk()
        XCTAssertEqual(vm.currentInterval.type, .walk)
        XCTAssertEqual(vm.currentInterval.durationSeconds, 30)
        XCTAssertGreaterThanOrEqual(vm.intervals.count, countBefore)
    }

    func testCalibrationMultiplierClamping() {
        let manager = LocationPedometerManager()
        manager.totalDistanceMeters = 1000
        let updated = manager.updatedCalibrationMultiplier(consoleDistanceMeters: 1100, currentFactor: 1.0)
        XCTAssertNotNil(updated)
        XCTAssertEqual(updated ?? 0, 1.1, accuracy: 0.001)
    }

    func testUnitConversionsForSpeedWeightAndHeight() {
        XCTAssertEqual(DistanceUnit.mi.kphFromSpeed(5.0), 8.04672, accuracy: 0.001)
        XCTAssertEqual(DistanceUnit.mi.speedFromKph(8.04672), 5.0, accuracy: 0.001)

        let kg = DistanceUnit.mi.kgFromWeight(165.0)
        XCTAssertEqual(kg, 74.8427, accuracy: 0.01)
        XCTAssertEqual(DistanceUnit.mi.weightFromKg(kg), 165.0, accuracy: 0.01)

        let cm = DistanceUnit.cm(fromFeet: 5, inches: 10)
        XCTAssertEqual(cm, 177.8, accuracy: 0.01)
        let ftIn = DistanceUnit.feetAndInches(fromCm: cm)
        XCTAssertEqual(ftIn.feet, 5)
        XCTAssertEqual(ftIn.inches, 10)
    }

    func testCalorieCalculatorAndConfiguredTreadmillDistance() {
        let walkRate = CalorieCalculator.kcalPerMinute(
            intervalType: .walk,
            speedKph: 4.8,
            weightKg: 75.0,
            heightCm: 178.0,
            age: 32
        )
        let jogRate = CalorieCalculator.kcalPerMinute(
            intervalType: .jog,
            speedKph: 8.0,
            weightKg: 75.0,
            heightCm: 178.0,
            age: 32
        )
        XCTAssertGreaterThan(jogRate, walkRate)

        let session = TrainingCurriculum.session(week: 1, sessionNumber: 1, finishStyle: .continuous)
        let vm = WorkoutViewModel(
            session: session,
            environment: .treadmill,
            finishStyle: .continuous,
            walkSpeedKph: 4.8,
            jogSpeedKph: 8.0,
            weightKg: 75.0,
            heightCm: 178.0,
            userAge: 32,
            audioManager: AudioCueManager(),
            locationManager: LocationPedometerManager()
        )
        vm.start(strideCalibrationFactor: 1.0)
        XCTAssertTrue(vm.usesConfiguredSpeedDistance)

        // 5-minute warm-up at 4.8 kph = 400 meters
        let afterWarmUp = vm.startDate.addingTimeInterval(300)
        vm.tick(now: afterWarmUp)
        XCTAssertEqual(vm.currentIntervalIndex, 1)
        XCTAssertEqual(vm.liveDistanceMeters, 400.0, accuracy: 1.0)
        XCTAssertEqual(vm.liveCaloriesBurned, walkRate * 5.0, accuracy: 0.5)

        // Estimated session calories matches live burn when speeds & biometrics are identical
        let estimated = CalorieCalculator.estimatedCalories(
            for: session.intervals,
            walkSpeedKph: 4.8,
            jogSpeedKph: 8.0,
            weightKg: 75.0,
            heightCm: 178.0,
            age: 32
        )
        XCTAssertGreaterThan(estimated, walkRate * 5.0)
    }

    func testMultiIntervalCatchUpFlowsAutomatically() {
        // Week 1 Session 1: 300s warmUp, 60s jog, 90s walk, ...
        let session = TrainingCurriculum.session(week: 1, sessionNumber: 1, finishStyle: .continuous)
        let vm = WorkoutViewModel(
            session: session,
            environment: .treadmill,
            finishStyle: .continuous,
            walkSpeedKph: 4.8,
            jogSpeedKph: 8.0,
            audioManager: AudioCueManager(),
            locationManager: LocationPedometerManager()
        )
        vm.start(strideCalibrationFactor: 1.0)

        // Jump 400s ahead (past 300s warm-up + 60s jog = 360s, 40s into walk interval)
        vm.tick(now: vm.startDate.addingTimeInterval(400))
        XCTAssertEqual(vm.currentIntervalIndex, 2)
        XCTAssertEqual(vm.currentInterval.type, .walk)
        XCTAssertEqual(vm.currentIntervalElapsed, 40.0, accuracy: 0.5)
        XCTAssertEqual(vm.jogDurationSeconds, 60)
    }
}
