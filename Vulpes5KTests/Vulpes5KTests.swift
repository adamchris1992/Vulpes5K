import AVFoundation
import Foundation
import XCTest
@testable import Vulpes5K

@MainActor
final class Vulpes5KTests: XCTestCase {
    func testCurriculumIncludesWeekZeroWhenEnabled() {
        // Week 0 + Weeks 1..20 = 21 weeks
        let plan = TrainingCurriculum.generatePlan(includeWeekZero: true, finishStyle: .continuous)
        XCTAssertEqual(plan.count, 21)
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

    func testWorkoutViewModelDateDeltaAndCueAnnouncements() {
        XCTAssertEqual(IntervalType.warmUp.title, "Warm-Up")
        XCTAssertEqual(IntervalType.walk.title, "Walk")
        XCTAssertEqual(IntervalType.jog.title, "Jog")
        XCTAssertEqual(IntervalType.coolDown.title, "Cool-Down")

        XCTAssertEqual(IntervalType.warmUp.cueAnnouncement, "Warm-up")
        XCTAssertEqual(IntervalType.walk.cueAnnouncement, "Walk")
        XCTAssertEqual(IntervalType.jog.cueAnnouncement, "Jog")
        XCTAssertEqual(IntervalType.coolDown.cueAnnouncement, "Cool-down")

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

        // Jump 400s ahead (past 300s warm-up + 30s jog = 330s, 70s into walk interval)
        vm.tick(now: vm.startDate.addingTimeInterval(400))
        XCTAssertEqual(vm.currentIntervalIndex, 2)
        XCTAssertEqual(vm.currentInterval.type, .walk)
        XCTAssertEqual(vm.currentIntervalElapsed, 70.0, accuracy: 0.5)
        XCTAssertEqual(vm.jogDurationSeconds, 30)
    }

    func testInclinePhaseWeeks13To20CurriculumAndCalories() {
        for week in 13...20 {
            for sessionNum in 1...3 {
                let s = TrainingCurriculum.session(week: week, sessionNumber: sessionNum, finishStyle: .continuous)
                XCTAssertTrue(s.isInclinePhase)
                XCTAssertTrue(s.hasDistanceSegments)
                let totalMeters = s.intervals.reduce(0.0) { $0 + ($1.distanceMeters ?? 0) }
                XCTAssertEqual(totalMeters, 5000.0, accuracy: 0.01, "Week \(week) Session \(sessionNum) must total 5.0 km")
            }
            let s3 = TrainingCurriculum.session(week: week, sessionNumber: 3, finishStyle: .continuous)
            XCTAssertEqual(s3.intervals.first?.inclinePercent ?? -1, 0.0, accuracy: 0.001)
        }

        let peakPyramid = TrainingCurriculum.session(week: 20, sessionNumber: 2, finishStyle: .continuous)
        XCTAssertEqual(peakPyramid.intervals.count, 11)
        XCTAssertEqual(peakPyramid.intervals.map(\.inclinePercent).max() ?? 0, 8.0, accuracy: 0.001)

        // Incline increases ACSM calorie burn
        let flatRate = CalorieCalculator.kcalPerMinute(intervalType: .jog, speedKph: 8.04672, inclinePercent: 0.0, weightKg: 75, heightCm: 175, age: 32)
        let hillRate = CalorieCalculator.kcalPerMinute(intervalType: .jog, speedKph: 8.04672, inclinePercent: 5.0, weightKg: 75, heightCm: 175, age: 32)
        XCTAssertGreaterThan(hillRate, flatRate)

        let w13s1 = TrainingCurriculum.session(week: 13, sessionNumber: 1, finishStyle: .continuous)
        let w13s3 = TrainingCurriculum.session(week: 13, sessionNumber: 3, finishStyle: .continuous)
        let s1Cal = CalorieCalculator.estimatedCalories(for: w13s1.intervals, finishStyle: .continuous, walkSpeedKph: nil, jogSpeedKph: nil, weightKg: 75, heightCm: 175, age: 32)
        let s3Cal = CalorieCalculator.estimatedCalories(for: w13s3.intervals, finishStyle: .continuous, walkSpeedKph: nil, jogSpeedKph: nil, weightKg: 75, heightCm: 175, age: 32)
        XCTAssertGreaterThan(s1Cal, s3Cal)
    }

    func testInclineDistanceSegmentAdvancementAndSession20Cap() {
        let s2 = TrainingCurriculum.session(week: 13, sessionNumber: 2, finishStyle: .galloway)
        let vm = WorkoutViewModel(
            session: s2,
            environment: .treadmill,
            finishStyle: .galloway,
            walkSpeedKph: 4.02336,
            jogSpeedKph: 8.04672,
            weightKg: 75.0,
            heightCm: 175.0,
            userAge: 32,
            audioManager: AudioCueManager(),
            locationManager: LocationPedometerManager()
        )
        vm.start(strideCalibrationFactor: 1.0)
        XCTAssertEqual(vm.currentIntervalIndex, 0)
        XCTAssertEqual(vm.currentInterval.inclinePercent, 0.0, accuracy: 0.001)

        // At 8.04672 kph (5.0 mph = 2.2352 m/s), 1000 m takes ~447.39s -> 460s crosses into segment 1 (2.0% incline)
        vm.tick(now: vm.startDate.addingTimeInterval(460))
        XCTAssertEqual(vm.currentIntervalIndex, 1)
        XCTAssertEqual(vm.currentInterval.inclinePercent, 2.0, accuracy: 0.001)
        XCTAssertEqual(vm.inclineBannerText, "Set Incline to 2.0%")
        XCTAssertGreaterThan(vm.liveCaloriesBurned, 0)

        // Verify progression unlocks Week 13 and caps at Week 20
        let settings = UserSettings(currentWeek: 12, currentSession: 3)
        settings.advanceSession(repeatCurrentWeek: false)
        XCTAssertEqual(settings.currentWeek, 13)
        XCTAssertEqual(settings.currentSession, 1)

        settings.currentWeek = 20
        settings.currentSession = 3
        settings.advanceSession(repeatCurrentWeek: false)
        XCTAssertEqual(settings.currentWeek, 20)
        XCTAssertEqual(settings.currentSession, 1)
    }

    func testMarimbaChimeBufferSynthesis() throws {
        let format = try XCTUnwrap(AVAudioFormat(standardFormatWithSampleRate: 44100.0, channels: 1))
        let warmUpBuffer = try XCTUnwrap(AudioCueManager.makeChimeBuffer(frequencies: [130.81, 261.63, 523.25], format: format))
        let jogBuffer = try XCTUnwrap(AudioCueManager.makeChimeBuffer(frequencies: [261.63, 523.25], format: format))
        let walkBuffer = try XCTUnwrap(AudioCueManager.makeChimeBuffer(frequencies: [523.25, 261.63], format: format))
        let coolDownBuffer = try XCTUnwrap(AudioCueManager.makeChimeBuffer(frequencies: [523.25, 261.63, 130.81], format: format))

        // 2-note: 0.50s spacing + 1.30s ring + 0.10s trailing pad = 1.90s at 44100 Hz
        XCTAssertEqual(jogBuffer.frameLength, 83790)
        XCTAssertEqual(walkBuffer.frameLength, 83790)
        // 3-note: 1.00s spacing + 1.30s ring + 0.10s trailing pad = 2.40s at 44100 Hz
        XCTAssertEqual(warmUpBuffer.frameLength, 105840)
        XCTAssertEqual(coolDownBuffer.frameLength, 105840)

        let jogSamples = try XCTUnwrap(jogBuffer.floatChannelData?[0])
        var peak: Float = 0
        for i in 0..<Int(jogBuffer.frameLength) {
            peak = max(peak, abs(jogSamples[i]))
        }
        XCTAssertEqual(peak, 0.56, accuracy: 0.01)
        // Last sample in trailing pad should be silent
        XCTAssertEqual(jogSamples[Int(jogBuffer.frameLength) - 1], 0.0, accuracy: 0.0001)

        let warmUpSamples = try XCTUnwrap(warmUpBuffer.floatChannelData?[0])
        var warmUpPeak: Float = 0
        for i in 0..<Int(warmUpBuffer.frameLength) {
            warmUpPeak = max(warmUpPeak, abs(warmUpSamples[i]))
        }
        XCTAssertEqual(warmUpPeak, 0.56, accuracy: 0.01)
        XCTAssertEqual(warmUpSamples[Int(warmUpBuffer.frameLength) - 1], 0.0, accuracy: 0.0001)
    }

    func testEndWorkoutEarlyMarksEndedEarlyFlag() {
        let session = TrainingCurriculum.session(week: 1, sessionNumber: 1, finishStyle: .continuous)
        let vm = WorkoutViewModel(
            session: session,
            environment: .treadmill,
            finishStyle: .continuous,
            audioManager: AudioCueManager(),
            locationManager: LocationPedometerManager()
        )
        var didCompleteCallbackFire = false
        vm.onWorkoutCompleted = {
            didCompleteCallbackFire = true
        }
        vm.start(strideCalibrationFactor: 1.0)
        XCTAssertFalse(vm.endedEarly)

        vm.endWorkoutEarly()
        XCTAssertTrue(didCompleteCallbackFire)
        XCTAssertTrue(vm.endedEarly)
    }
}
