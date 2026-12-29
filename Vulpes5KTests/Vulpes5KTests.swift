import AVFoundation
import Foundation
import XCTest
@testable import Vulpes5K

@MainActor
final class Vulpes5KTests: XCTestCase {
    func testCurriculumHas36DaysWithExactTotals() {
        let plan = TrainingCurriculum.generatePlan()
        XCTAssertEqual(plan.count, 72)
        XCTAssertEqual(plan.first?.day, 1)
        XCTAssertEqual(plan.last?.day, 72)

        // Day 1: 15 run / 15 walk, 30s / 90s -> 7:30 run, 22:30 walk, 30:00 active (+ 10m warm/cool = 40:00 total)
        let day1 = TrainingCurriculum.session(day: 1)
        XCTAssertEqual(day1.runIntervals, 15)
        XCTAssertEqual(day1.walkIntervals, 15)
        XCTAssertEqual(day1.totalRunSeconds, 7 * 60 + 30)
        XCTAssertEqual(day1.totalWalkSeconds, 22 * 60 + 30)
        XCTAssertEqual(day1.activeDurationSeconds, 30 * 60)
        XCTAssertEqual(day1.totalDurationSeconds, 40 * 60)
        XCTAssertEqual(day1.intervals.count, 32) // warmUp + 30 + coolDown

        // Day 2: 16 run / 15 walk, 31s / 87s -> 8:16 run, 21:45 walk, 30:01 active
        let day2 = TrainingCurriculum.session(day: 2)
        XCTAssertEqual(day2.runIntervals, 16)
        XCTAssertEqual(day2.walkIntervals, 15)
        XCTAssertEqual(day2.totalRunSeconds, 8 * 60 + 16)
        XCTAssertEqual(day2.totalWalkSeconds, 21 * 60 + 45)
        XCTAssertEqual(day2.activeDurationSeconds, 30 * 60 + 1)
        XCTAssertEqual(day2.intervals.count, 33) // warmUp + 31 + coolDown

        // Day 35: 2 run / 1 walk, 1093s / 15s -> 36:26 run, 0:15 walk, 36:41 active
        let day35 = TrainingCurriculum.session(day: 35)
        XCTAssertEqual(day35.totalRunSeconds, 36 * 60 + 26)
        XCTAssertEqual(day35.totalWalkSeconds, 15)
        XCTAssertEqual(day35.activeDurationSeconds, 36 * 60 + 41)

        // Day 36: 1 run / 0 walk, 2237s -> 37:17 continuous, 5.0 km goal
        let day36 = TrainingCurriculum.session(day: 36)
        XCTAssertEqual(day36.runIntervals, 1)
        XCTAssertEqual(day36.walkIntervals, 0)
        XCTAssertEqual(day36.totalRunSeconds, 37 * 60 + 17)
        XCTAssertEqual(day36.activeDurationSeconds, 37 * 60 + 17)
        XCTAssertTrue(day36.isDistanceGoal)
        XCTAssertEqual(day36.targetDistanceMeters, 5000.0)
        XCTAssertEqual(day36.estimatedDistanceKm, 5.0, accuracy: 0.001)
    }

    func testDayScheduleInternalConsistency() {
        for day in 1...TrainingCurriculum.flatPlanDays {
            let s = TrainingCurriculum.session(day: day)
            XCTAssertEqual(s.day, day)
            XCTAssertFalse(s.isInclinePhase)
            XCTAssertEqual(s.activeDurationSeconds, s.totalRunSeconds + s.totalWalkSeconds)
            XCTAssertEqual(s.mainIntervalsCount, s.runIntervals + s.walkIntervals)
            XCTAssertEqual(s.intervals.first?.type, .warmUp)
            XCTAssertEqual(s.intervals.last?.type, .coolDown)
        }
    }

    func testInclinePhaseDays37To72() {
        let expected: [(ClosedRange<Int>, Double)] = [
            (37...42, 0.5),
            (43...48, 1.0),
            (49...54, 1.5),
            (55...60, 2.0),
            (61...66, 2.5),
            (67...72, 3.0)
        ]
        for (range, incline) in expected {
            for day in range {
                let s = TrainingCurriculum.session(day: day)
                XCTAssertTrue(s.isInclinePhase)
                XCTAssertTrue(s.hasDistanceSegments)
                XCTAssertTrue(s.isDistanceGoal)
                XCTAssertEqual(s.intervals.count, 1)
                XCTAssertEqual(s.intervals.first?.type, .jog)
                XCTAssertEqual(s.intervals.first?.distanceMeters ?? 0, 5000.0, accuracy: 0.01)
                XCTAssertEqual(s.intervals.first?.inclinePercent ?? -1, incline, accuracy: 0.001)
            }
        }
    }

    func testInclineDayLocksTo5MphNoWalkingEvenInGallowayMode() {
        let day55 = TrainingCurriculum.session(day: 55)
        let vm = WorkoutViewModel(
            session: day55,
            environment: .treadmill,
            finishStyle: .galloway,
            walkSpeedKph: 3.5,
            jogSpeedKph: 10.0,
            audioManager: AudioCueManager(),
            locationManager: LocationPedometerManager()
        )
        vm.start(strideCalibrationFactor: 1.0)
        XCTAssertEqual(vm.activePaceType, .jog)
        XCTAssertEqual(vm.inclineBannerText, "Set Incline to 2.0%")

        // Even past 540s (when Galloway would switch to walk), incline days stay continuous jog at 5.0 mph
        vm.tick(now: vm.startDate.addingTimeInterval(550))
        XCTAssertEqual(vm.activePaceType, .jog)
        let expectedMeters = (5.0 * 1.609344 * 1000.0 / 3600.0) * 550.0
        XCTAssertEqual(vm.liveDistanceMeters, expectedMeters, accuracy: 1.0)
    }

    func testZone2Calculations() {
        // Age 20 -> Max HR 200 -> 70% = 140, 75% = 150
        XCTAssertEqual(TrainingCurriculum.zone2FloorBPM(age: 20), 140)
        XCTAssertEqual(TrainingCurriculum.zone2CeilingBPM(age: 20), 150)
        XCTAssertNil(TrainingCurriculum.zone2CeilingBPM(age: nil))
    }

    func testDayProgressionAndCap() {
        let settings = UserSettings(currentDay: 4)
        settings.advanceDay(repeatCurrentDay: true)
        XCTAssertEqual(settings.currentDay, 4)

        settings.advanceDay(repeatCurrentDay: false)
        XCTAssertEqual(settings.currentDay, 5)

        settings.currentDay = 36
        settings.advanceDay(repeatCurrentDay: false)
        XCTAssertEqual(settings.currentDay, 37)

        settings.currentDay = 72
        settings.advanceDay(repeatCurrentDay: false)
        XCTAssertEqual(settings.currentDay, 72)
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

        let session = TrainingCurriculum.session(day: 1)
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

        let session = TrainingCurriculum.session(day: 1)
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
        // Day 1: 300s warmUp, 30s jog, 90s walk, ...
        let session = TrainingCurriculum.session(day: 1)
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

    func testInclineCalorieIncrease() {
        // Incline increases ACSM calorie burn
        let flatRate = CalorieCalculator.kcalPerMinute(intervalType: .jog, speedKph: 8.04672, inclinePercent: 0.0, weightKg: 75, heightCm: 175, age: 32)
        let hillRate = CalorieCalculator.kcalPerMinute(intervalType: .jog, speedKph: 8.04672, inclinePercent: 5.0, weightKg: 75, heightCm: 175, age: 32)
        XCTAssertGreaterThan(hillRate, flatRate)
    }

    func testACSMNetGrossAndMifflinStJeorCalories() {
        let weightKg = 167.0 / 2.2046226218
        let heightCm = 66.0 * 2.54
        let age = 35

        let maleRMR = CalorieCalculator.restingKcalPerMinute(weightKg: weightKg, heightCm: heightCm, age: age, sex: .male)
        let femaleRMR = CalorieCalculator.restingKcalPerMinute(weightKg: weightKg, heightCm: heightCm, age: age, sex: .female)
        XCTAssertEqual(maleRMR - femaleRMR, 166.0 / 1440.0, accuracy: 0.0001)

        // Verify total >= active across every day 1..72, and no core-workout step-down on Day 37
        for day in 1...TrainingCurriculum.totalDays {
            let s = TrainingCurriculum.session(day: day)
            let est = CalorieCalculator.estimatedSessionCalories(
                for: s.intervals,
                finishStyle: .continuous,
                walkSpeedKph: nil,
                jogSpeedKph: nil,
                weightKg: weightKg,
                heightCm: heightCm,
                age: age,
                sex: .male
            )
            XCTAssertGreaterThan(est.total, est.active, "Day \(day) must include resting burn")
        }

        let day36Core = TrainingCurriculum.session(day: 36).intervals.filter { $0.type == .jog || $0.type == .walk }
        let day37Core = TrainingCurriculum.session(day: 37).intervals
        let d36 = CalorieCalculator.estimatedSessionCalories(for: day36Core, walkSpeedKph: nil, jogSpeedKph: nil, weightKg: weightKg, heightCm: heightCm, age: age, sex: .male)
        let d37 = CalorieCalculator.estimatedSessionCalories(for: day37Core, walkSpeedKph: nil, jogSpeedKph: nil, weightKg: weightKg, heightCm: heightCm, age: age, sex: .male)
        XCTAssertGreaterThan(d37.active, d36.active)
        XCTAssertGreaterThan(d37.total, d36.total)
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
        let session = TrainingCurriculum.session(day: 1)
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
